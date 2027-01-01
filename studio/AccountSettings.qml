import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

Item {
    id: panel
    readonly property var editorColors: StudioPalette.forItem(panel)
    required property var account
    property var youtubeAccount: null
    property var obsAccount: null
    property var obsState: null
    property var fileBrowser: null
    property var i18n: null
    property real popupZoom: 1
    property bool active: false
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function categoryLabel(cat) {
        return cat === "Autres outils" ? tr("studio.accounts.otherTools", null, "Autres outils") : cat
    }
    property string category: "Twitch"
    property string pendingDisconnectId: ""
    property string pendingDisconnectLogin: ""
    property string pendingYtDisconnectId: ""
    property string pendingYtDisconnectLabel: ""
    property bool ytConfigExpanded: false
    property string ytAuthMethodDraft: "browser"
    readonly property var ytAuthMethodChoices: [
        { value: "browser", label: panel.tr("studio.accounts.youtubeMethodBrowser", null, "Navigateur (OAuth Desktop — retour local)") },
        { value: "device", label: panel.tr("studio.accounts.youtubeMethodDevice", null, "Code appareil (google.com/device)") }
    ]
    signal obsReconnectRequested()
    signal manageFavoritesRequested(string accountId)
    readonly property var twitchAccounts: {
        if (!account) return []
        if (account.revision !== undefined) account.revision
        if (Array.isArray(account.accounts)) return account.accounts
        if (account.info && account.info.connected && account.info.user_id)
            return [account.info]
        return []
    }
    readonly property var youtubeAccounts: {
        if (!youtubeAccount) return []
        if (youtubeAccount.revision !== undefined) youtubeAccount.revision
        if (Array.isArray(youtubeAccount.accounts)) return youtubeAccount.accounts
        if (youtubeAccount.info && youtubeAccount.info.connected && youtubeAccount.info.channel_id)
            return [youtubeAccount.info]
        return []
    }
    function requestDisconnect(accountId, login) {
        pendingDisconnectId = accountId || ""
        pendingDisconnectLogin = login || ""
        disconnectDialog.open()
    }
    function requestYtDisconnect(channelId, label) {
        pendingYtDisconnectId = channelId || ""
        pendingYtDisconnectLabel = label || ""
        youtubeDisconnectDialog.open()
    }
    function syncObsFields() {
        if (!obsAccount || !obsAccount.info) return
        if (!obsHostField.activeFocus) obsHostField.text = obsAccount.info.host || "127.0.0.1"
        if (!obsPortField.activeFocus) obsPortField.text = String(obsAccount.info.port || 4455)
        obsAutoReconnectSwitch.checked = obsAccount.info.auto_reconnect !== false
        if (!obsReconnectAttemptsField.activeFocus)
            obsReconnectAttemptsField.text = String(obsAccount.info.reconnect_attempts !== undefined ? obsAccount.info.reconnect_attempts : 5)
    }
    onActiveChanged: {
        if (active && account) account.refresh()
        if (active && youtubeAccount) youtubeAccount.refresh()
        if (active && obsAccount) obsAccount.refresh()
    }
    Connections {
        target: panel.obsAccount
        function onInfoChanged() { panel.syncObsFields() }
    }
    function browseYoutubeClientJson() {
        if (!fileBrowser || typeof fileBrowser.open !== "function" || !youtubeAccount) return
        fileBrowser.open({
            target: "studio",
            mode: "file",
            title: panel.tr("studio.accounts.youtubeImportDialogTitle", null, "Importer le fichier client_secret.json Google"),
            contextKey: "youtube_client_json",
            extensions: ["json"],
            thumbnails: false,
            layout: "list"
        }, function(pickedPath) {
            if (pickedPath && panel.youtubeAccount) {
                panel.youtubeAccount.importConfigFile(String(pickedPath), panel.ytAuthMethodDraft)
                panel.ytConfigExpanded = false
            }
        })
    }
    Connections {
        target: panel.youtubeAccount
        function onInfoChanged() {
            if (panel.youtubeAccount && panel.youtubeAccount.info && panel.youtubeAccount.info.auth_method) {
                panel.ytAuthMethodDraft = panel.youtubeAccount.info.auth_method === "device" ? "device" : "browser"
            }
        }
        function onAuthUrlReady(url) {
            if (panel.active && url) {
                Qt.openUrlExternally(url)
            }
        }
    }
    component Note: Text {
        Layout.fillWidth: true; color: panel.editorColors.muted; font.pixelSize: 13
        wrapMode: Text.WordWrap; textFormat: Text.PlainText
    }
    component Heading: Text {
        Layout.fillWidth: true; color: panel.editorColors.text; font.bold: true; font.pixelSize: 20
        textFormat: Text.PlainText
    }
    component Rule: Rectangle { Layout.fillWidth: true; height: 1; color: panel.editorColors.border }
    component PermissionRow: RowLayout {
        property string label: ""
        property bool granted: false
        Layout.fillWidth: true
        Text { Layout.fillWidth: true; text: parent.label; color: panel.editorColors.text; font.pixelSize: 14 }
        Text { text: parent.granted ? panel.tr("studio.accounts.granted", null, "Autorisé") : panel.tr("studio.accounts.notGranted", null, "Non autorisé"); color: parent.granted ? panel.editorColors.accentText : panel.editorColors.muted; font.pixelSize: 13 }
    }
    RowLayout {
        anchors.fill: parent; spacing: 14
        Rectangle {
            Layout.preferredWidth: 232; Layout.minimumWidth: 232; Layout.fillHeight: true
            radius: 12; color: panel.editorColors.panel
            border.width: 1; border.color: panel.editorColors.border
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 10
                ScrollView {
                    id: accountNavScroll
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentWidth: availableWidth; clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        width: accountNavScroll.availableWidth; spacing: 12

                        // Distinct card group 1: Platforms
                        Rectangle {
                            objectName: "accountsNavGroupPlatforms"
                            Layout.fillWidth: true
                            implicitHeight: platformsGroupCol.implicitHeight + 16
                            radius: 10
                            color: panel.editorColors.bg
                            border.width: 1
                            border.color: (panel.category === "Twitch" || panel.category === "YouTube")
                                ? panel.editorColors.accent : panel.editorColors.border

                            ColumnLayout {
                                id: platformsGroupCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4; Layout.rightMargin: 4; Layout.bottomMargin: 2
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: panel.tr("studio.accounts.platformsHeading", null, "PLATEFORMES").toUpperCase()
                                        color: panel.editorColors.accentText
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        implicitWidth: 20; implicitHeight: 18; radius: 9
                                        color: panel.editorColors.surface
                                        border.width: 1; border.color: panel.editorColors.border
                                        Text {
                                            anchors.centerIn: parent
                                            text: "2"
                                            color: panel.editorColors.muted
                                            font.pixelSize: 10
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.bottomMargin: 2
                                    height: 1
                                    color: panel.editorColors.border
                                    opacity: 0.65
                                }

                                Repeater {
                                    model: ["Twitch", "YouTube"]
                                    StudioNavButton { required property string modelData; Layout.fillWidth: true; text: panel.categoryLabel(modelData); selected: panel.category === modelData; onClicked: panel.category = modelData }
                                }
                            }
                        }

                        // Distinct card group 2: Tools
                        Rectangle {
                            objectName: "accountsNavGroupTools"
                            Layout.fillWidth: true
                            implicitHeight: toolsGroupCol.implicitHeight + 16
                            radius: 10
                            color: panel.editorColors.bg
                            border.width: 1
                            border.color: (panel.category === "OBS Studio" || panel.category === "Autres outils")
                                ? panel.editorColors.accent : panel.editorColors.border

                            ColumnLayout {
                                id: toolsGroupCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4; Layout.rightMargin: 4; Layout.bottomMargin: 2
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: panel.tr("studio.accounts.toolsHeading", null, "OUTILS").toUpperCase()
                                        color: panel.editorColors.accentText
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        implicitWidth: 20; implicitHeight: 18; radius: 9
                                        color: panel.editorColors.surface
                                        border.width: 1; border.color: panel.editorColors.border
                                        Text {
                                            anchors.centerIn: parent
                                            text: "2"
                                            color: panel.editorColors.muted
                                            font.pixelSize: 10
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.bottomMargin: 2
                                    height: 1
                                    color: panel.editorColors.border
                                    opacity: 0.65
                                }

                                Repeater {
                                    model: ["OBS Studio", "Autres outils"]
                                    StudioNavButton { required property string modelData; Layout.fillWidth: true; text: panel.categoryLabel(modelData); selected: panel.category === modelData; onClicked: panel.category = modelData }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: panel.editorColors.border
                    opacity: 0.6
                }
                Note { text: panel.tr("studio.accounts.independentNote", null, "Les connexions sont indépendantes des thèmes et des pages.") }
            }
        }
        ScrollView {
            id: accountScroll
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentWidth: availableWidth
            ColumnLayout {
                width: accountScroll.availableWidth; spacing: 12
                Heading { text: panel.categoryLabel(panel.category); font.pixelSize: 24 }
                Note {
                    text: panel.category === "Twitch"
                        ? panel.tr("studio.accounts.twitchIntro", null, "Connecte un ou plusieurs comptes Twitch et gère les favoris affiliés à chaque compte. Chaque widget Twitch choisit son compte dans l’inspecteur.")
                        : panel.category === "YouTube"
                            ? panel.tr("studio.accounts.youtubeIntro", null, "Connecte un ou plusieurs comptes YouTube via Google OAuth 2.0 pour le profil actif. Les identifiants et jetons sont enregistrés localement en mode 600.")
                            : panel.category === "OBS Studio"
                                ? panel.tr("studio.accounts.obsIntro", null, "Connexion locale OBS WebSocket v5 (OBS Studio 28+) pour les widgets OBS et Streaming (état du stream, sélection de scènes).")
                                : panel.tr("studio.accounts.comingSoonIntro", null, "Cette intégration sera disponible dans une prochaine version.")
                }
                ColumnLayout {
                    visible: panel.category === "Twitch"
                    Layout.fillWidth: true
                    spacing: 12
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: twitchHeaderContent.implicitHeight + 28
                        radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                        ColumnLayout {
                            id: twitchHeaderContent
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                            spacing: 10
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Heading {
                                        font.pixelSize: 17
                                        text: panel.twitchAccounts.length === 0
                                            ? panel.tr("studio.accounts.twitchNone", null, "Aucun compte Twitch connecté")
                                            : (panel.twitchAccounts.length === 1
                                                ? panel.tr("studio.accounts.twitchOne", null, "1 compte Twitch configuré (sélectionné par défaut)")
                                                : panel.tr("studio.accounts.twitchMany", { count: panel.twitchAccounts.length }, panel.twitchAccounts.length + " comptes Twitch configurés"))
                                    }
                                    Note { text: panel.account.changing ? panel.tr("studio.accounts.updatingAccounts", null, "Mise à jour des comptes en cours…") : (panel.account.info.configured ? panel.tr("studio.accounts.twitchPerAccountNote", null, "Chaque compte possède ses propres favoris Twitch et autorisations chat.") : panel.account.info.message) }
                                }
                                StudioButton {
                                    objectName: "twitchAddAccountButton"
                                    text: panel.twitchAccounts.length === 0 ? panel.tr("studio.accounts.connectTwitch", null, "Connecter Twitch") : panel.tr("studio.accounts.addAccount", null, "+ Ajouter un compte")
                                    highlighted: true
                                    enabled: panel.account.info.configured && !panel.account.busy
                                    onClicked: panel.account.start("add")
                                }
                                StudioButton { text: panel.tr("studio.accounts.refresh", null, "Actualiser"); enabled: !panel.account.busy; onClicked: panel.account.refresh() }
                            }
                            Note { visible: !panel.account.info.configured; text: panel.tr("studio.accounts.twitchConfigRequired", null, "Configuration initiale requise : python3 backend/configure_twitch.py (Client ID et secret). Aucun secret n’est affiché ici.") }
                            Rectangle {
                                Layout.fillWidth: true; visible: panel.account.operation === "authorize" || panel.account.operation === "add"; implicitHeight: deviceContent.implicitHeight + 24
                                radius: 6; color: panel.editorColors.bg; border.color: panel.editorColors.border
                                ColumnLayout {
                                    id: deviceContent
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                    spacing: 8
                                    Heading { text: panel.account.operation === "add" ? panel.tr("studio.accounts.addTwitchAccount", null, "Ajouter un compte Twitch") : panel.tr("studio.accounts.twitchAuthTitle", null, "Autorisation Twitch"); font.pixelSize: 16 }
                                    Note { text: panel.account.deviceCode ? panel.tr("studio.accounts.deviceCodePrompt", null, "Ouvre Twitch, connecte-toi au compte voulu et saisis ce code. Ne le partage pas.") : panel.tr("studio.accounts.deviceCodePreparing", null, "Préparation du code d’autorisation…") }
                                    Text { Layout.fillWidth: true; visible: panel.account.deviceCode !== ""; text: panel.account.deviceCode; font.pixelSize: 26; font.bold: true; color: panel.editorColors.accent; textFormat: Text.PlainText }
                                    RowLayout {
                                        StudioButton { text: panel.tr("studio.accounts.openTwitch", null, "Ouvrir Twitch"); enabled: panel.account.deviceCode !== ""; onClicked: Qt.openUrlExternally("https://www.twitch.tv/activate") }
                                        StudioButton { text: panel.tr("studio.accounts.cancel", null, "Annuler"); onClicked: panel.account.cancel() }
                                    }
                                }
                            }
                            Note { visible: panel.account.feedback !== ""; text: panel.account.feedback }
                            Note { visible: panel.account.changing; text: panel.tr("studio.accounts.chatPausedNote", null, "Le chat et l’envoi sont suspendus. La lecture vidéo continue.") }
                        }
                    }
                    Repeater {
                        model: panel.twitchAccounts
                        delegate: Rectangle {
                            id: accountCard
                            required property var modelData
                            required property int index
                            objectName: "twitchAccountCard-" + modelData.user_id
                            Layout.fillWidth: true
                            implicitHeight: accountCardContent.implicitHeight + 32
                            radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                            ColumnLayout {
                                id: accountCardContent
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                                spacing: 10
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 12
                                    Rectangle {
                                        width: 48; height: 48; radius: 24; color: "#49366b"
                                        Text { anchors.centerIn: parent; text: accountCard.modelData.login ? accountCard.modelData.login.slice(0, 1).toUpperCase() : "T"; font.pixelSize: 22; font.bold: true; color: "#e5d6ff"; textFormat: Text.PlainText }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            Heading { Layout.fillWidth: false; text: accountCard.modelData.login ? "@" + accountCard.modelData.login : panel.tr("studio.accounts.accountFallback", { id: accountCard.modelData.user_id }, "Compte #" + accountCard.modelData.user_id) }
                                            Rectangle {
                                                visible: panel.twitchAccounts.length === 1
                                                color: panel.editorColors.surface
                                                border.color: panel.editorColors.accent
                                                border.width: 1
                                                radius: 10
                                                implicitWidth: defaultBadgeText.implicitWidth + 14
                                                implicitHeight: 22
                                                Text {
                                                    id: defaultBadgeText
                                                    anchors.centerIn: parent
                                                    text: panel.tr("studio.accounts.defaultBadge", null, "Par défaut")
                                                    color: panel.editorColors.accentText
                                                    font.pixelSize: 11; font.bold: true; textFormat: Text.PlainText
                                                }
                                            }
                                            Item { Layout.fillWidth: true }
                                        }
                                        Note { text: panel.account.changing ? panel.tr("studio.accounts.operationInProgress", null, "Opération en cours…") : (accountCard.modelData.message || (accountCard.modelData.connected ? panel.tr("studio.accounts.twitchVerified", null, "Compte Twitch vérifié.") : panel.tr("studio.accounts.authRenewNeeded", null, "Autorisation à renouveler."))) }
                                    }
                                }
                                Rule {}
                                PermissionRow { label: panel.tr("studio.accounts.permRead", null, "Lecture du chat"); granted: accountCard.modelData.read === true && !panel.account.changing }
                                PermissionRow { label: panel.tr("studio.accounts.permWrite", null, "Écriture et réponses"); granted: accountCard.modelData.write === true && !panel.account.changing }
                                PermissionRow { label: panel.tr("studio.accounts.permFollows", null, "Lecture des chaînes suivies"); granted: accountCard.modelData.follows === true && !panel.account.changing }
                                Rule {}
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    StudioButton {
                                        objectName: "manageFavoritesButton-" + accountCard.modelData.user_id
                                        text: panel.tr("studio.accounts.manageFavorites", null, "Gérer les favoris…")
                                        highlighted: true
                                        enabled: !panel.account.busy
                                        onClicked: panel.manageFavoritesRequested(accountCard.modelData.user_id)
                                    }
                                    StudioButton {
                                        text: !accountCard.modelData.connected ? panel.tr("studio.accounts.reconnect", null, "Reconnecter") : (accountCard.modelData.write && accountCard.modelData.follows === true ? panel.tr("studio.accounts.renew", null, "Renouveler") : panel.tr("studio.accounts.completePerms", null, "Compléter les autorisations"))
                                        enabled: panel.account.info.configured && !panel.account.busy
                                        onClicked: panel.account.start("authorize", accountCard.modelData.user_id)
                                    }
                                    StudioButton {
                                        objectName: "disconnectAccountButton-" + accountCard.modelData.user_id
                                        text: panel.tr("studio.accounts.disconnectLocal", null, "Déconnecter localement")
                                        enabled: !panel.account.busy
                                        onClicked: panel.requestDisconnect(accountCard.modelData.user_id, accountCard.modelData.login)
                                    }
                                }
                            }
                        }
                    }
                    Note {
                        visible: panel.twitchAccounts.length > 0
                        text: panel.tr("studio.accounts.twitchMultiNote", null, "Le compte d’envoi et les favoris sont propres à chaque compte Twitch connecté. Sélectionne le compte voulu sur chaque widget dans Pages et widgets.")
                    }
                }
                Rectangle {
                    visible: panel.category === "OBS Studio"; Layout.fillWidth: true; implicitHeight: obsContent.implicitHeight + 32
                    radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                    ColumnLayout {
                        id: obsContent
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 12
                        RowLayout {
                            Layout.fillWidth: true; spacing: 12
                            Rectangle {
                                width: 48; height: 48; radius: 24; color: panel.editorColors.surface; border.color: panel.editorColors.border; border.width: 1
                                Text { anchors.centerIn: parent; text: "OBS"; font.pixelSize: 14; font.bold: true; color: panel.editorColors.accent }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 3
                                Heading { text: panel.obsAccount && panel.obsAccount.info.configured ? (panel.obsState && panel.obsState.obs_connected ? panel.tr("studio.accounts.obsConnected", null, "OBS WebSocket connecté") : panel.tr("studio.accounts.obsConfigured", null, "OBS WebSocket configuré")) : panel.tr("studio.accounts.obsNotConfigured", null, "OBS WebSocket non configuré") }
                                Note { text: panel.obsAccount && panel.obsAccount.info.configured && panel.obsState && panel.obsState.message ? panel.obsState.message : (panel.obsAccount ? panel.obsAccount.info.message : panel.tr("studio.accounts.obsUnavailable", null, "Service OBS indisponible.")) }
                            }
                            StudioButton {
                                objectName: "obsReconnectButton"
                                visible: !!panel.obsAccount && panel.obsAccount.info.configured && !(panel.obsState && panel.obsState.obs_connected)
                                text: panel.tr("studio.accounts.reconnect", null, "Reconnecter")
                                highlighted: true
                                enabled: !panel.obsAccount.busy
                                onClicked: panel.obsReconnectRequested()
                            }
                            StudioButton { text: panel.tr("studio.accounts.refresh", null, "Actualiser"); enabled: !!panel.obsAccount && !panel.obsAccount.busy; onClicked: panel.obsAccount.refresh() }
                        }
                        Rule {}
                        Note { text: panel.tr("studio.accounts.obsGuide", null, "Dans OBS Studio : Outils → Paramètres du serveur WebSocket → Activer le serveur WebSocket. Le mot de passe est enregistré localement en mode 600 (obs.json), jamais dans dashboard.json.") }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.accounts.obsHost", null, "Adresse hôte") }
                                TextField {
                                    id: obsHostField
                                    objectName: "obsHostField"
                                    Layout.fillWidth: true; Layout.preferredHeight: 38
                                    text: panel.obsAccount && panel.obsAccount.info.host ? panel.obsAccount.info.host : "127.0.0.1"
                                    placeholderText: "127.0.0.1"
                                    selectByMouse: true
                                    color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                                    selectionColor: panel.editorColors.accent; selectedTextColor: panel.editorColors.onAccent
                                    font.pixelSize: 14
                                    background: StudioControlBackground { owner: obsHostField; ink: panel.editorColors; down: false; focused: obsHostField.activeFocus; radius: 4 }
                                }
                            }
                            ColumnLayout {
                                Layout.preferredWidth: 120; spacing: 4
                                StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.accounts.obsPort", null, "Port") }
                                TextField {
                                    id: obsPortField
                                    objectName: "obsPortField"
                                    Layout.fillWidth: true; Layout.preferredHeight: 38
                                    text: panel.obsAccount && panel.obsAccount.info.port ? String(panel.obsAccount.info.port) : "4455"
                                    placeholderText: "4455"
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    selectByMouse: true
                                    color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                                    selectionColor: panel.editorColors.accent; selectedTextColor: panel.editorColors.onAccent
                                    font.pixelSize: 14
                                    background: StudioControlBackground { owner: obsPortField; ink: panel.editorColors; down: false; focused: obsPortField.activeFocus; radius: 4 }
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.accounts.obsPassword", null, "Mot de passe WebSocket (optionnel)") }
                            TextField {
                                id: obsPasswordField
                                objectName: "obsPasswordField"
                                Layout.fillWidth: true; Layout.preferredHeight: 38
                                echoMode: TextInput.Password
                                placeholderText: panel.obsAccount && panel.obsAccount.info.has_password ? panel.tr("studio.accounts.obsPasswordSaved", null, "Mot de passe enregistré — laisser vide pour conserver") : panel.tr("studio.accounts.obsPasswordEmpty", null, "Laisser vide si authentification désactivée")
                                selectByMouse: true
                                color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                                selectionColor: panel.editorColors.accent; selectedTextColor: panel.editorColors.onAccent
                                font.pixelSize: 14
                                background: StudioControlBackground { owner: obsPasswordField; ink: panel.editorColors; down: false; focused: obsPasswordField.activeFocus; radius: 4 }
                            }
                        }
                        Rule {}
                        RowLayout {
                            Layout.fillWidth: true; spacing: 12
                            StudioSwitch {
                                id: obsAutoReconnectSwitch
                                objectName: "obsAutoReconnectSwitch"
                                text: panel.tr("studio.accounts.obsAutoReconnect", null, "Reconnexion automatique en cas de perte de connexion")
                                checked: panel.obsAccount && panel.obsAccount.info.auto_reconnect !== undefined ? panel.obsAccount.info.auto_reconnect : true
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            enabled: obsAutoReconnectSwitch.checked
                            opacity: enabled ? 1.0 : 0.55
                            StudioFieldLabel { Layout.fillWidth: true; theme: panel.editorColors; text: panel.tr("studio.accounts.obsReconnectAttempts", null, "Tentatives de reconnexion (0 = illimité, max 99)") }
                            StudioButton {
                                text: "−"
                                enabled: obsAutoReconnectSwitch.checked && (parseInt(obsReconnectAttemptsField.text, 10) || 0) > 0
                                onClicked: {
                                    const cur = Math.max(0, Math.min(99, parseInt(obsReconnectAttemptsField.text, 10) || 0))
                                    obsReconnectAttemptsField.text = String(Math.max(0, cur - 1))
                                }
                            }
                            TextField {
                                id: obsReconnectAttemptsField
                                objectName: "obsReconnectAttemptsField"
                                Layout.preferredWidth: 64; Layout.preferredHeight: 34
                                horizontalAlignment: TextInput.AlignHCenter
                                inputMethodHints: Qt.ImhDigitsOnly
                                text: panel.obsAccount && panel.obsAccount.info.reconnect_attempts !== undefined ? String(panel.obsAccount.info.reconnect_attempts) : "5"
                                selectByMouse: true
                                color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                                selectionColor: panel.editorColors.accent; selectedTextColor: panel.editorColors.onAccent
                                font.pixelSize: 14
                                background: StudioControlBackground { owner: obsReconnectAttemptsField; ink: panel.editorColors; down: false; focused: obsReconnectAttemptsField.activeFocus; radius: 4 }
                            }
                            StudioButton {
                                text: "+"
                                enabled: obsAutoReconnectSwitch.checked && (parseInt(obsReconnectAttemptsField.text, 10) || 0) < 99
                                onClicked: {
                                    const cur = Math.max(0, Math.min(99, parseInt(obsReconnectAttemptsField.text, 10) || 0))
                                    obsReconnectAttemptsField.text = String(Math.min(99, cur + 1))
                                }
                            }
                        }
                        Note { text: panel.tr("studio.accounts.obsSingleConnNote", null, "Une connexion unique reste ouverte tant qu’un compte OBS est configuré et est réutilisée par tous les widgets OBS.") }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            StudioButton {
                                objectName: "obsSaveButton"
                                text: panel.tr("studio.accounts.save", null, "Enregistrer")
                                highlighted: true
                                enabled: !!panel.obsAccount && !panel.obsAccount.busy
                                onClicked: {
                                    const keep = panel.obsAccount.info.has_password === true && obsPasswordField.text.length === 0
                                    panel.obsAccount.save(obsHostField.text, obsPortField.text, obsPasswordField.text, keep, obsAutoReconnectSwitch.checked, obsReconnectAttemptsField.text)
                                    obsPasswordField.text = ""
                                }
                            }
                            StudioButton {
                                objectName: "obsTestButton"
                                text: panel.tr("studio.accounts.testConnection", null, "Tester la connexion")
                                enabled: !!panel.obsAccount && panel.obsAccount.info.configured && !panel.obsAccount.busy
                                onClicked: panel.obsAccount.testConnection()
                            }
                            StudioButton {
                                objectName: "obsClearButton"
                                text: panel.tr("studio.accounts.clear", null, "Effacer")
                                enabled: !!panel.obsAccount && panel.obsAccount.info.configured && !panel.obsAccount.busy
                                onClicked: {
                                    obsPasswordField.text = ""
                                    panel.obsAccount.clear()
                                }
                            }
                        }
                        Note { visible: !!panel.obsAccount && panel.obsAccount.feedback !== ""; text: panel.obsAccount ? panel.obsAccount.feedback : "" }
                        Text {
                            visible: !!panel.obsAccount && panel.obsAccount.testMessage !== ""
                            Layout.fillWidth: true
                            text: panel.obsAccount ? panel.obsAccount.testMessage : ""
                            color: panel.obsAccount && panel.obsAccount.testOk ? panel.editorColors.accentText : panel.editorColors.muted
                            font.pixelSize: 13; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                        }
                    }
                }
                ColumnLayout {
                    visible: panel.category === "YouTube"
                    Layout.fillWidth: true
                    spacing: 12
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: ytHeaderContent.implicitHeight + 28
                        radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                        ColumnLayout {
                            id: ytHeaderContent
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                            spacing: 10
                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Rectangle {
                                    width: 40; height: 40; radius: 20
                                    color: panel.editorColors.surface
                                    border.width: 1; border.color: panel.editorColors.border
                                    Image {
                                        anchors.centerIn: parent
                                        width: 22; height: 22
                                        source: Qt.resolvedUrl("icons/brands/youtube.svg")
                                        sourceSize.width: 44; sourceSize.height: 44
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Heading {
                                        font.pixelSize: 17
                                        text: panel.youtubeAccounts.length === 0
                                            ? panel.tr("studio.accounts.youtubeNone", null, "Aucun compte YouTube connecté")
                                            : (panel.youtubeAccounts.length === 1
                                                ? panel.tr("studio.accounts.youtubeOne", null, "1 compte YouTube configuré (sélectionné par défaut)")
                                                : panel.tr("studio.accounts.youtubeMany", { count: panel.youtubeAccounts.length }, panel.youtubeAccounts.length + " comptes YouTube configurés"))
                                    }
                                    Note {
                                        text: panel.youtubeAccount && panel.youtubeAccount.changing
                                            ? panel.tr("studio.accounts.updatingAccounts", null, "Mise à jour des comptes en cours…")
                                            : (panel.youtubeAccount && panel.youtubeAccount.info && panel.youtubeAccount.info.configured
                                                ? panel.tr("studio.accounts.youtubePerProfileNote", null, "Les comptes YouTube et identifiants OAuth sont isolés pour le profil actif.")
                                                : (panel.youtubeAccount && panel.youtubeAccount.info ? panel.youtubeAccount.info.message : panel.tr("studio.accounts.youtubeUnavailable", null, "Service YouTube indisponible.")))
                                    }
                                }
                                StudioButton {
                                    objectName: "youtubeAddAccountButton"
                                    text: panel.youtubeAccounts.length === 0 ? panel.tr("studio.accounts.connectYoutube", null, "Connecter YouTube") : panel.tr("studio.accounts.addAccount", null, "+ Ajouter un compte")
                                    highlighted: true
                                    enabled: !!panel.youtubeAccount && !panel.youtubeAccount.busy
                                    onClicked: {
                                        if (!panel.youtubeAccount.info || panel.youtubeAccount.info.configured !== true) {
                                            panel.ytConfigExpanded = true
                                            if (panel.fileBrowser && typeof panel.fileBrowser.open === "function") {
                                                panel.browseYoutubeClientJson()
                                            }
                                            return
                                        }
                                        panel.youtubeAccount.start(panel.youtubeAccount.info.auth_method === "device" ? "add-device" : "add")
                                    }
                                }
                                StudioButton {
                                    text: panel.tr("studio.accounts.refresh", null, "Actualiser")
                                    enabled: !!panel.youtubeAccount && !panel.youtubeAccount.busy
                                    onClicked: panel.youtubeAccount.refresh()
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                visible: !!panel.youtubeAccount && panel.youtubeAccount.authorizing
                                implicitHeight: ytAuthBox.implicitHeight + 24
                                radius: 6; color: panel.editorColors.bg; border.color: panel.editorColors.border
                                ColumnLayout {
                                    id: ytAuthBox
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                    spacing: 8
                                    Heading {
                                        text: (panel.youtubeAccount && (panel.youtubeAccount.operation === "add" || panel.youtubeAccount.operation === "add-device"))
                                            ? panel.tr("studio.accounts.addYoutubeAccount", null, "Ajouter un compte YouTube")
                                            : panel.tr("studio.accounts.youtubeAuthTitle", null, "Autorisation Google / YouTube")
                                        font.pixelSize: 16
                                    }
                                    Note {
                                        visible: !panel.youtubeAccount || !panel.youtubeAccount.deviceFlowActive
                                        text: panel.youtubeAccount && panel.youtubeAccount.authUrl
                                            ? panel.tr("studio.accounts.youtubeAuthAutoOpened", null, "La page de connexion Google s’est ouverte dans ton navigateur. Valide l’autorisation pour connecter ta chaîne (ou clique ci-dessous pour la rouvrir).")
                                            : panel.tr("studio.accounts.youtubeAuthPreparing", null, "Préparation de l’autorisation Google OAuth…")
                                    }
                                    Note {
                                        visible: !!panel.youtubeAccount && panel.youtubeAccount.deviceFlowActive
                                        text: panel.youtubeAccount && panel.youtubeAccount.deviceCode
                                            ? panel.tr("studio.accounts.youtubeDeviceCodePrompt", null, "Ouvre la page d’autorisation Google, connecte-toi au compte voulu et saisis ce code. Ne le partage pas.")
                                            : panel.tr("studio.accounts.deviceCodePreparing", null, "Préparation du code d’autorisation…")
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        visible: !!panel.youtubeAccount && panel.youtubeAccount.deviceFlowActive && panel.youtubeAccount.deviceCode !== ""
                                        text: panel.youtubeAccount ? panel.youtubeAccount.deviceCode : ""
                                        font.pixelSize: 26; font.bold: true
                                        color: panel.editorColors.accent
                                        textFormat: Text.PlainText
                                    }
                                    RowLayout {
                                        spacing: 8
                                        StudioButton {
                                            objectName: "youtubeOpenGoogleButton"
                                            highlighted: true
                                            visible: !panel.youtubeAccount || !panel.youtubeAccount.deviceFlowActive
                                            text: panel.tr("studio.accounts.openGoogle", null, "Ouvrir Google")
                                            enabled: !!panel.youtubeAccount && panel.youtubeAccount.authUrl !== ""
                                            onClicked: Qt.openUrlExternally(panel.youtubeAccount.authUrl)
                                        }
                                        StudioButton {
                                            objectName: "youtubeOpenGoogleDeviceButton"
                                            highlighted: true
                                            visible: !!panel.youtubeAccount && panel.youtubeAccount.deviceFlowActive
                                            text: panel.tr("studio.accounts.openGoogleDevice", null, "Ouvrir google.com/device")
                                            enabled: !!panel.youtubeAccount && panel.youtubeAccount.deviceCode !== ""
                                            onClicked: Qt.openUrlExternally(panel.youtubeAccount.verificationUrl || "https://www.google.com/device")
                                        }
                                        StudioButton {
                                            text: panel.tr("studio.accounts.cancel", null, "Annuler")
                                            onClicked: panel.youtubeAccount.cancel()
                                        }
                                    }
                                }
                            }
                            Note { visible: !!panel.youtubeAccount && panel.youtubeAccount.feedback !== ""; text: panel.youtubeAccount ? panel.youtubeAccount.feedback : "" }
                        }
                    }

                    Rectangle {
                        objectName: "youtubeAppConfigCard"
                        Layout.fillWidth: true
                        implicitHeight: ytConfigCol.implicitHeight + 28
                        radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                        ColumnLayout {
                            id: ytConfigCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                            spacing: 10
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Heading {
                                        font.pixelSize: 16
                                        text: panel.tr("studio.accounts.youtubeAppTitle", null, "Application Google OAuth 2.0")
                                    }
                                    Note {
                                        text: panel.youtubeAccount && panel.youtubeAccount.info && panel.youtubeAccount.info.configured
                                            ? panel.tr("studio.accounts.youtubeAppConfiguredHint", { clientId: panel.youtubeAccount.info.client_id_hint || "" }, "Client ID configuré : " + (panel.youtubeAccount.info.client_id_hint || ""))
                                            : panel.tr("studio.accounts.youtubeAppNotConfigured", null, "Non configurée — renseigne un Client ID OAuth Desktop Google pour connecter YouTube.")
                                    }
                                }
                                StudioButton {
                                    visible: !!panel.youtubeAccount && panel.youtubeAccount.info && panel.youtubeAccount.info.configured === true
                                    text: panel.ytConfigExpanded ? panel.tr("studio.accounts.hideConfig", null, "Masquer") : panel.tr("studio.accounts.editConfig", null, "Modifier")
                                    onClicked: panel.ytConfigExpanded = !panel.ytConfigExpanded
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                visible: !panel.youtubeAccount || !panel.youtubeAccount.info || panel.youtubeAccount.info.configured !== true || panel.ytConfigExpanded
                                spacing: 10
                                Rule {}
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    visible: !!panel.fileBrowser
                                    StudioButton {
                                        objectName: "youtubeImportJsonButton"
                                        highlighted: true
                                        text: panel.tr("studio.accounts.youtubeImportJson", null, "Importer client_secret.json…")
                                        enabled: !!panel.youtubeAccount && !panel.youtubeAccount.busy
                                        onClicked: panel.browseYoutubeClientJson()
                                    }
                                    StudioButton {
                                        objectName: "youtubeOpenConsoleButton"
                                        text: panel.tr("studio.accounts.youtubeOpenConsole", null, "Google Cloud Console ↗")
                                        onClicked: Qt.openUrlExternally("https://console.cloud.google.com/apis/credentials")
                                    }
                                    Note {
                                        Layout.fillWidth: true
                                        text: panel.tr("studio.accounts.youtubeImportJsonHint", null, "Zéro copier-coller : importe le fichier JSON téléchargé depuis Google Cloud Console (partagé entre tous tes profils).")
                                    }
                                }
                                Note {
                                    text: panel.ytAuthMethodDraft === "device"
                                        ? panel.tr("studio.accounts.youtubeGuideDevice", null, "Dans Google Cloud Console : APIs & Services → Activer YouTube Data API v3 → Identifiants → ID client OAuth 2.0 (TV et appareils à saisie limitée). Enregistré localement en mode 600 (youtube-app.json) dans le profil actif.")
                                        : panel.tr("studio.accounts.youtubeGuide", null, "Dans Google Cloud Console : APIs & Services → Activer YouTube Data API v3 → Identifiants → ID client OAuth 2.0 (Application de bureau). Enregistré localement en mode 600 (youtube-app.json) dans le profil actif, jamais dans dashboard.json.")
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.accounts.youtubeAuthMethod", null, "Méthode d’autorisation Google") }
                                    StudioComboBox {
                                        objectName: "youtubeAuthMethodCombo"
                                        Layout.fillWidth: true
                                        popupZoom: panel.popupZoom
                                        model: panel.ytAuthMethodChoices
                                        textRole: "label"
                                        valueRole: "value"
                                        currentIndex: panel.ytAuthMethodDraft === "device" ? 1 : 0
                                        onActivated: idx => { panel.ytAuthMethodDraft = panel.ytAuthMethodChoices[idx].value }
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.accounts.youtubeClientId", null, "Client ID Google") }
                                    TextField {
                                        id: ytClientIdField
                                        objectName: "youtubeClientIdField"
                                        Layout.fillWidth: true; Layout.preferredHeight: 38
                                        placeholderText: panel.youtubeAccount && panel.youtubeAccount.info && panel.youtubeAccount.info.client_id_hint ? panel.youtubeAccount.info.client_id_hint : "1234567890-xxxx.apps.googleusercontent.com"
                                        selectByMouse: true
                                        color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                                        selectionColor: panel.editorColors.accent; selectedTextColor: panel.editorColors.onAccent
                                        font.pixelSize: 14
                                        background: StudioControlBackground { owner: ytClientIdField; ink: panel.editorColors; down: false; focused: ytClientIdField.activeFocus; radius: 4 }
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.accounts.youtubeClientSecret", null, "Client Secret Google") }
                                    TextField {
                                        id: ytClientSecretField
                                        objectName: "youtubeClientSecretField"
                                        Layout.fillWidth: true; Layout.preferredHeight: 38
                                        echoMode: TextInput.Password
                                        placeholderText: panel.youtubeAccount && panel.youtubeAccount.info && panel.youtubeAccount.info.has_secret ? panel.tr("studio.accounts.youtubeSecretSaved", null, "Secret enregistré — laisser vide pour conserver") : panel.tr("studio.accounts.youtubeSecretEmpty", null, "GOCSPX-…")
                                        selectByMouse: true
                                        color: panel.editorColors.text; placeholderTextColor: panel.editorColors.muted
                                        selectionColor: panel.editorColors.accent; selectedTextColor: panel.editorColors.onAccent
                                        font.pixelSize: 14
                                        background: StudioControlBackground { owner: ytClientSecretField; ink: panel.editorColors; down: false; focused: ytClientSecretField.activeFocus; radius: 4 }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    StudioButton {
                                        objectName: "youtubeSaveConfigButton"
                                        text: panel.tr("studio.accounts.save", null, "Enregistrer")
                                        highlighted: true
                                        enabled: !!panel.youtubeAccount && !panel.youtubeAccount.busy && (ytClientIdField.text.trim().length > 0 || panel.youtubeAccount.info.configured === true)
                                        onClicked: {
                                            const keepCid = panel.youtubeAccount.info.configured === true && ytClientIdField.text.trim().length === 0
                                            const keepSecret = panel.youtubeAccount.info.has_secret === true && ytClientSecretField.text.length === 0
                                            panel.youtubeAccount.saveConfig(ytClientIdField.text.trim(), ytClientSecretField.text.trim(), keepSecret, panel.ytAuthMethodDraft, keepCid)
                                            ytClientSecretField.text = ""
                                            panel.ytConfigExpanded = false
                                        }
                                    }
                                    StudioButton {
                                        objectName: "youtubeClearConfigButton"
                                        text: panel.tr("studio.accounts.clear", null, "Effacer")
                                        enabled: !!panel.youtubeAccount && panel.youtubeAccount.info.configured === true && !panel.youtubeAccount.busy
                                        onClicked: {
                                            ytClientIdField.text = ""
                                            ytClientSecretField.text = ""
                                            panel.youtubeAccount.clearConfig()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Repeater {
                        model: panel.youtubeAccounts
                        delegate: Rectangle {
                            id: ytCard
                            required property var modelData
                            required property int index
                            objectName: "youtubeAccountCard-" + modelData.channel_id
                            Layout.fillWidth: true
                            implicitHeight: ytCardContent.implicitHeight + 32
                            radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                            ColumnLayout {
                                id: ytCardContent
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                                spacing: 10
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 12
                                    Rectangle {
                                        width: 48; height: 48; radius: 24; color: "#7a1d2a"
                                        Text {
                                            anchors.centerIn: parent
                                            text: ytCard.modelData.title ? ytCard.modelData.title.slice(0, 1).toUpperCase() : "Y"
                                            font.pixelSize: 22; font.bold: true; color: "#ffd7dc"; textFormat: Text.PlainText
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            Heading {
                                                Layout.fillWidth: false
                                                text: ytCard.modelData.title || ytCard.modelData.handle || panel.tr("studio.accounts.accountFallback", { id: ytCard.modelData.channel_id }, "Compte #" + ytCard.modelData.channel_id)
                                            }
                                            Text {
                                                visible: !!(ytCard.modelData.handle && ytCard.modelData.title)
                                                text: ytCard.modelData.handle || ""
                                                color: panel.editorColors.muted
                                                font.pixelSize: 13; textFormat: Text.PlainText
                                            }
                                            Rectangle {
                                                visible: panel.youtubeAccounts.length === 1
                                                color: panel.editorColors.surface
                                                border.color: panel.editorColors.accent
                                                border.width: 1
                                                radius: 10
                                                implicitWidth: ytDefaultBadge.implicitWidth + 14
                                                implicitHeight: 22
                                                Text {
                                                    id: ytDefaultBadge
                                                    anchors.centerIn: parent
                                                    text: panel.tr("studio.accounts.defaultBadge", null, "Par défaut")
                                                    color: panel.editorColors.accentText
                                                    font.pixelSize: 11; font.bold: true; textFormat: Text.PlainText
                                                }
                                            }
                                            Item { Layout.fillWidth: true }
                                        }
                                        Note {
                                            text: panel.youtubeAccount && panel.youtubeAccount.changing
                                                ? panel.tr("studio.accounts.operationInProgress", null, "Opération en cours…")
                                                : (ytCard.modelData.message || (ytCard.modelData.connected ? panel.tr("studio.accounts.youtubeVerified", null, "Compte YouTube vérifié.") : panel.tr("studio.accounts.authRenewNeeded", null, "Autorisation à renouveler.")))
                                        }
                                    }
                                }
                                Rule {}
                                PermissionRow { label: panel.tr("studio.accounts.youtubePermRead", null, "Lecture de la chaîne et des lives"); granted: ytCard.modelData.read === true && !(panel.youtubeAccount && panel.youtubeAccount.changing) }
                                PermissionRow { label: panel.tr("studio.accounts.youtubePermWrite", null, "Chat live (lecture et écriture)"); granted: ytCard.modelData.write === true && !(panel.youtubeAccount && panel.youtubeAccount.changing) }
                                Rule {}
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    StudioButton {
                                        text: !ytCard.modelData.connected
                                            ? panel.tr("studio.accounts.reconnect", null, "Reconnecter")
                                            : (ytCard.modelData.write ? panel.tr("studio.accounts.renew", null, "Renouveler") : panel.tr("studio.accounts.completePerms", null, "Compléter les autorisations"))
                                        enabled: !!panel.youtubeAccount && panel.youtubeAccount.info.configured === true && !panel.youtubeAccount.busy
                                        onClicked: panel.youtubeAccount.start(panel.youtubeAccount.info.auth_method === "device" ? "authorize-device" : "authorize", ytCard.modelData.channel_id)
                                    }
                                    StudioButton {
                                        objectName: "disconnectYoutubeButton-" + ytCard.modelData.channel_id
                                        text: panel.tr("studio.accounts.disconnectLocal", null, "Déconnecter localement")
                                        enabled: !!panel.youtubeAccount && !panel.youtubeAccount.busy
                                        onClicked: panel.requestYtDisconnect(ytCard.modelData.channel_id, ytCard.modelData.handle || ytCard.modelData.title || ytCard.modelData.channel_id)
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: panel.category !== "Twitch" && panel.category !== "YouTube" && panel.category !== "OBS Studio"; Layout.fillWidth: true; implicitHeight: 116; radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                    ColumnLayout {
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        Heading { text: panel.tr("studio.accounts.comingSoonTitle", null, "À venir"); font.pixelSize: 17 }
                        Note { text: panel.tr("studio.accounts.otherComingSoon", null, "Cet espace accueillera de nouvelles intégrations.") }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
    Dialog {
        palette: panel.palette
        id: disconnectDialog
        parent: Overlay.overlay
        scale: Math.max(0.75, Math.min(2.0, Number.isFinite(panel.popupZoom) ? panel.popupZoom : 1))
        title: panel.pendingDisconnectLogin ? panel.tr("studio.accounts.disconnectTitleLogin", { login: panel.pendingDisconnectLogin }, "Déconnecter @" + panel.pendingDisconnectLogin + " ?") : panel.tr("studio.accounts.disconnectTitleGeneric", null, "Déconnecter le compte Twitch ?"); standardButtons: Dialog.Yes | Dialog.No; modal: true
        header: Item {
            implicitHeight: twitchDiscTitle.implicitHeight + 16
            StudioDialogDragHandle { anchors.fill: parent; dialog: disconnectDialog }
            Text {
                id: twitchDiscTitle
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                text: disconnectDialog.title
                color: panel.editorColors.text
                font.pixelSize: 15
                font.bold: true
                elide: Text.ElideRight
            }
        }
        // Fix the Dialog implicit width itself, independent of wrapped Text sizing.
        implicitWidth: 350 + leftPadding + rightPadding
        objectName: "twitchDisconnectDialog"
        contentItem: Text { wrapMode: Text.WordWrap; text: panel.tr("studio.accounts.disconnectBody", null, "Le jeton chat local de ce compte sera supprimé. Ses favoris enregistrés localement, la lecture vidéo et la configuration de l’application restent intacts. Pour révoquer l’accès distant, utilise les paramètres Twitch."); color: panel.editorColors.text; textFormat: Text.PlainText }
        onAccepted: {
            const targetId = panel.pendingDisconnectId
            panel.pendingDisconnectId = ""
            panel.pendingDisconnectLogin = ""
            if (targetId) panel.account.start("disconnect", targetId)
            else panel.account.start("disconnect")
        }
    }
    Dialog {
        palette: panel.palette
        id: youtubeDisconnectDialog
        parent: Overlay.overlay
        scale: Math.max(0.75, Math.min(2.0, Number.isFinite(panel.popupZoom) ? panel.popupZoom : 1))
        title: panel.pendingYtDisconnectLabel
            ? panel.tr("studio.accounts.youtubeDisconnectTitleLabel", { name: panel.pendingYtDisconnectLabel }, "Déconnecter " + panel.pendingYtDisconnectLabel + " ?")
            : panel.tr("studio.accounts.youtubeDisconnectTitleGeneric", null, "Déconnecter le compte YouTube ?")
        standardButtons: Dialog.Yes | Dialog.No; modal: true
        header: Item {
            implicitHeight: ytDiscTitle.implicitHeight + 16
            StudioDialogDragHandle { anchors.fill: parent; dialog: youtubeDisconnectDialog }
            Text {
                id: ytDiscTitle
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                text: youtubeDisconnectDialog.title
                color: panel.editorColors.text
                font.pixelSize: 15
                font.bold: true
                elide: Text.ElideRight
            }
        }
        implicitWidth: 350 + leftPadding + rightPadding
        objectName: "youtubeDisconnectDialog"
        contentItem: Text {
            wrapMode: Text.WordWrap
            text: panel.tr("studio.accounts.youtubeDisconnectBody", null, "Le jeton YouTube local de ce compte sera supprimé pour le profil actif. La configuration de l’application reste intacte. Pour révoquer l’accès distant, utilise les paramètres de ton compte Google.")
            color: panel.editorColors.text
            textFormat: Text.PlainText
        }
        onAccepted: {
            const targetId = panel.pendingYtDisconnectId
            panel.pendingYtDisconnectId = ""
            panel.pendingYtDisconnectLabel = ""
            if (panel.youtubeAccount) {
                if (targetId) panel.youtubeAccount.start("disconnect", targetId)
                else panel.youtubeAccount.start("disconnect")
            }
        }
    }
}
