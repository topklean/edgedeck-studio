import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

Item {
    id: panel
    readonly property var editorColors: StudioPalette.forItem(panel)
    required property var account
    property var obsAccount: null
    property var obsState: null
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
    function requestDisconnect(accountId, login) {
        pendingDisconnectId = accountId || ""
        pendingDisconnectLogin = login || ""
        disconnectDialog.open()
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
        if (active && obsAccount) obsAccount.refresh()
    }
    Connections {
        target: panel.obsAccount
        function onInfoChanged() { panel.syncObsFields() }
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
                Note { text: panel.category === "Twitch" ? panel.tr("studio.accounts.twitchIntro", null, "Connecte un ou plusieurs comptes Twitch et gère les favoris affiliés à chaque compte. Chaque widget Twitch choisit son compte dans l’inspecteur.") : panel.category === "OBS Studio" ? panel.tr("studio.accounts.obsIntro", null, "Connexion locale OBS WebSocket v5 (OBS Studio 28+) pour les widgets OBS et Streaming (état du stream, sélection de scènes).") : panel.tr("studio.accounts.comingSoonIntro", null, "Cette intégration sera disponible dans une prochaine version.") }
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
                Rectangle {
                    visible: panel.category !== "Twitch" && panel.category !== "OBS Studio"; Layout.fillWidth: true; implicitHeight: 116; radius: 8; color: panel.editorColors.panel; border.color: panel.editorColors.border
                    ColumnLayout {
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        Heading { text: panel.tr("studio.accounts.comingSoonTitle", null, "À venir"); font.pixelSize: 17 }
                        Note { text: panel.category === "YouTube" ? panel.tr("studio.accounts.youtubeComingSoon", null, "Connexion de compte et chat YouTube.") : panel.tr("studio.accounts.otherComingSoon", null, "Cet espace accueillera de nouvelles intégrations.") }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
    Dialog {
        palette: panel.palette
        id: disconnectDialog
        scale: Math.max(0.75, Math.min(2.0, Number.isFinite(panel.popupZoom) ? panel.popupZoom : 1))
        title: panel.pendingDisconnectLogin ? panel.tr("studio.accounts.disconnectTitleLogin", { login: panel.pendingDisconnectLogin }, "Déconnecter @" + panel.pendingDisconnectLogin + " ?") : panel.tr("studio.accounts.disconnectTitleGeneric", null, "Déconnecter le compte Twitch ?"); standardButtons: Dialog.Yes | Dialog.No; modal: true; anchors.centerIn: parent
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
}
