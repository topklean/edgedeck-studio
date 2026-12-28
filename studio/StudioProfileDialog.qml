import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

Popup {
    id: dlg
    objectName: "studioProfileDialog"
    property var studioThemeScope: null
    property real popupZoom: 1
    readonly property var editorColors: studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(dlg)
    property var profileManager: null
    property var store: null
    property var service: null
    property var i18n: (service && service.i18n) ? service.i18n : null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function trn(baseKey, count, params, fallbackOne, fallbackOther) {
        if (i18n && typeof i18n.tn === "function") return i18n.tn(baseKey, count, params, fallbackOne, fallbackOther)
        const p = Object.assign({ count: count }, params || {})
        return tr(baseKey, p, Math.abs(Number(count)) === 1 ? fallbackOne : fallbackOther)
    }

    // "create" | "clone" | "manage"
    property string mode: "manage"
    property string cloneSourceId: ""
    property string editingProfileId: ""
    property string confirmDeleteId: ""

    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    anchors.centerIn: Overlay.overlay
    width: Math.min(720, Math.max(500, (Overlay.overlay ? Overlay.overlay.width : 720) - 48))
    height: mode === "manage"
        ? Math.min(600, Math.max(420, (Overlay.overlay ? Overlay.overlay.height : 600) - 48))
        : Math.min(540, Math.max(380, (Overlay.overlay ? Overlay.overlay.height : 540) - 48))
    padding: 0

    readonly property var profilesList: {
        if (!profileManager) return []
        profileManager.revision
        return profileManager.profiles || []
    }
    readonly property string activeProfileId: profileManager ? profileManager.activeProfileId : ""

    function openCreate() {
        mode = "create"
        editingProfileId = ""
        confirmDeleteId = ""
        createNameField.text = ""
        createDescField.text = ""
        createSwitchToggle.checked = true
        open()
        Qt.callLater(function() { createNameField.forceActiveFocus() })
    }

    function openClone(sourceId) {
        mode = "clone"
        editingProfileId = ""
        confirmDeleteId = ""
        const targetId = sourceId || activeProfileId || (profilesList.length > 0 ? profilesList[0].id : "")
        cloneSourceId = targetId
        const src = profileManager && profileManager.profileById ? profileManager.profileById(targetId) : null
        cloneNameField.text = src ? tr("studio.profiles.copySuffix", { name: src.name }, src.name + " (copie)") : tr("studio.profiles.defaultNewName", null, "Nouveau profil")
        cloneDescField.text = src && src.description ? src.description : ""
        cloneLayoutSwitch.checked = true
        cloneTwitchSwitch.checked = true
        cloneObsSwitch.checked = true
        clonePlaylistsSwitch.checked = true
        cloneSwitchToggle.checked = true
        open()
        Qt.callLater(function() { cloneNameField.forceActiveFocus(); cloneNameField.selectAll() })
    }

    function openManage() {
        mode = "manage"
        editingProfileId = ""
        confirmDeleteId = ""
        if (profileManager && profileManager.refresh) profileManager.refresh()
        open()
    }

    function _profileSummary(entry) {
        if (!entry) return ""
        const isCurrent = entry.id === activeProfileId
        let pCount = entry.pageCount || 0
        let wCount = entry.widgetCount || 0
        let tCount = entry.twitchAccountCount || 0
        let obsOn = !!entry.obsConfigured
        if (isCurrent && store) {
            store.revision
            if (store.pages) pCount = store.pages.count
            if (store.widgets) wCount = store.widgets.count
        }
        if (isCurrent && service) {
            if (service.twitchAccount) tCount = service.twitchAccount.accountCount
            if (service.obsAccount && service.obsAccount.info) obsOn = !!service.obsAccount.info.configured
        }
        const parts = []
        parts.push(trn("studio.profiles.pageCount", pCount, null, "{count} page", "{count} pages"))
        parts.push(trn("studio.pages.widgetCount", wCount, null, "{count} widget", "{count} widgets"))
        if (tCount > 0) parts.push("Twitch (" + tCount + ")")
        if (obsOn) parts.push("OBS")
        if (entry.playlistCount > 0) parts.push(trn("studio.profiles.playlistCount", entry.playlistCount, null, "{count} playlist", "{count} playlists"))
        return parts.join(" · ")
    }

    Overlay.modal: Rectangle { color: "#80000000" }

    background: Rectangle {
        radius: 12
        color: dlg.editorColors.panel
        border.width: 1
        border.color: dlg.editorColors.accent
    }

    contentItem: ColumnLayout {
        readonly property var studioThemeScope: dlg.studioThemeScope
        anchors.fill: parent
        anchors.margins: 18
        spacing: 14

        // Header + mode tabs
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Text {
                Layout.fillWidth: true
                text: dlg.mode === "create" ? dlg.tr("studio.profiles.titleCreate", null, "Nouveau profil de configuration")
                    : dlg.mode === "clone" ? dlg.tr("studio.profiles.titleClone", null, "Cloner un profil")
                    : dlg.tr("studio.profiles.titleManage", null, "Gérer les profils")
                color: dlg.editorColors.text
                font.pixelSize: 20
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            RowLayout {
                spacing: 6
                StudioButton {
                    objectName: "profileTabManage"
                    text: dlg.tr("studio.profiles.tabProfiles", null, "Profils")
                    highlighted: dlg.mode === "manage"
                    onClicked: dlg.openManage()
                }
                StudioButton {
                    objectName: "profileTabCreate"
                    text: dlg.tr("studio.profiles.tabNew", null, "+ Nouveau")
                    highlighted: dlg.mode === "create"
                    onClicked: dlg.openCreate()
                }
                StudioButton {
                    objectName: "profileTabClone"
                    text: dlg.tr("studio.profiles.tabClone", null, "Cloner")
                    highlighted: dlg.mode === "clone"
                    onClicked: dlg.openClone(dlg.activeProfileId)
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: dlg.editorColors.border
            opacity: 0.7
        }

        // Status feedback banner
        Rectangle {
            Layout.fillWidth: true
            visible: !!dlg.profileManager && dlg.profileManager.lastError && dlg.profileManager.lastMessage.length > 0
            implicitHeight: errTxt.implicitHeight + 12
            radius: 6
            color: dlg.editorColors.surface
            border.width: 1
            border.color: dlg.editorColors.danger
            Text {
                id: errTxt
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                text: dlg.profileManager ? dlg.profileManager.lastMessage : ""
                color: dlg.editorColors.danger
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }

        // MODE 1: CREATE NEW PROFILE
        ColumnLayout {
            visible: dlg.mode === "create"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: dlg.tr("studio.profiles.createIntro", null, "Crée un profil vierge et indépendant (pages, widgets, réglages, comptes Twitch/OBS et playlists isolés).")
                color: dlg.editorColors.muted
                font.pixelSize: 13
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            StudioFieldLabel { text: dlg.tr("studio.profiles.nameLabel", null, "Nom du profil"); color: dlg.editorColors.text }
            TextField {
                id: createNameField
                objectName: "profileCreateNameField"
                Layout.fillWidth: true
                implicitHeight: 36
                placeholderText: dlg.tr("studio.profiles.namePlaceholder", null, "Ex. Streaming, Bureau, Gaming, Invité…")
                placeholderTextColor: dlg.editorColors.muted
                color: dlg.editorColors.text
                selectionColor: dlg.editorColors.accent
                selectedTextColor: dlg.editorColors.onAccent
                font.pixelSize: 13
                maximumLength: 64
                selectByMouse: true
                leftPadding: 10; rightPadding: 10
                background: Rectangle {
                    radius: 6
                    color: dlg.editorColors.bg
                    border.width: 1
                    border.color: createNameField.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
                }
                onAccepted: if (createNameField.text.trim().length > 0) createConfirmBtn.clicked()
            }

            StudioFieldLabel { text: dlg.tr("studio.profiles.descLabel", null, "Description (facultatif)"); color: dlg.editorColors.text }
            TextField {
                id: createDescField
                objectName: "profileCreateDescField"
                Layout.fillWidth: true
                implicitHeight: 36
                placeholderText: dlg.tr("studio.profiles.descPlaceholder", null, "Usage prévu pour ce profil…")
                placeholderTextColor: dlg.editorColors.muted
                color: dlg.editorColors.text
                selectionColor: dlg.editorColors.accent
                selectedTextColor: dlg.editorColors.onAccent
                font.pixelSize: 13
                maximumLength: 200
                selectByMouse: true
                leftPadding: 10; rightPadding: 10
                background: Rectangle {
                    radius: 6
                    color: dlg.editorColors.bg
                    border.width: 1
                    border.color: createDescField.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
                }
            }

            StudioSwitch {
                id: createSwitchToggle
                Layout.fillWidth: true
                text: dlg.tr("studio.profiles.switchNow", null, "Basculer immédiatement sur ce profil")
                checked: true
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }
                StudioButton { text: dlg.tr("studio.profiles.cancel", null, "Annuler"); onClicked: dlg.close() }
                StudioButton {
                    id: createConfirmBtn
                    objectName: "profileCreateConfirmButton"
                    highlighted: true
                    text: dlg.tr("studio.profiles.createConfirm", null, "Créer le profil")
                    enabled: !!dlg.profileManager && !dlg.profileManager.busy && createNameField.text.trim().length > 0
                    onClicked: {
                        dlg.profileManager.createProfile(createNameField.text.trim(), createDescField.text.trim(), createSwitchToggle.checked)
                        dlg.close()
                    }
                }
            }
        }

        // MODE 2: CLONE EXISTING PROFILE
        ColumnLayout {
            visible: dlg.mode === "clone"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                StudioFieldLabel { text: dlg.tr("studio.profiles.sourceLabel", null, "Profil source"); color: dlg.editorColors.text }
                StudioComboBox {
                    id: cloneSourceCombo
                    objectName: "profileCloneSourceCombo"
                    Layout.fillWidth: true
                    popupZoom: dlg.popupZoom
                    model: dlg.profilesList
                    textRole: "name"
                    valueRole: "id"
                    currentIndex: {
                        for (let i = 0; i < dlg.profilesList.length; ++i) {
                            if (dlg.profilesList[i].id === dlg.cloneSourceId) return i
                        }
                        return 0
                    }
                    onActivated: idx => {
                        if (idx >= 0 && idx < dlg.profilesList.length) {
                            const src = dlg.profilesList[idx]
                            dlg.cloneSourceId = src.id
                            cloneNameField.text = dlg.tr("studio.profiles.copySuffix", { name: src.name }, src.name + " (copie)")
                        }
                    }
                }
            }

            StudioFieldLabel { text: dlg.tr("studio.profiles.cloneNameLabel", null, "Nom du nouveau profil"); color: dlg.editorColors.text }
            TextField {
                id: cloneNameField
                objectName: "profileCloneNameField"
                Layout.fillWidth: true
                implicitHeight: 34
                placeholderText: dlg.tr("studio.profiles.cloneNamePlaceholder", null, "Nom du clone…")
                placeholderTextColor: dlg.editorColors.muted
                color: dlg.editorColors.text
                selectionColor: dlg.editorColors.accent
                selectedTextColor: dlg.editorColors.onAccent
                font.pixelSize: 13
                maximumLength: 64
                selectByMouse: true
                leftPadding: 10; rightPadding: 10
                background: Rectangle {
                    radius: 6
                    color: dlg.editorColors.bg
                    border.width: 1
                    border.color: cloneNameField.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
                }
            }

            StudioFieldLabel { text: dlg.tr("studio.profiles.descLabel", null, "Description (facultatif)"); color: dlg.editorColors.text }
            TextField {
                id: cloneDescField
                Layout.fillWidth: true
                implicitHeight: 34
                placeholderText: dlg.tr("studio.profiles.cloneDescPlaceholder", null, "Notes sur ce clone…")
                placeholderTextColor: dlg.editorColors.muted
                color: dlg.editorColors.text
                selectionColor: dlg.editorColors.accent
                selectedTextColor: dlg.editorColors.onAccent
                font.pixelSize: 13
                maximumLength: 200
                selectByMouse: true
                leftPadding: 10; rightPadding: 10
                background: Rectangle {
                    radius: 6
                    color: dlg.editorColors.bg
                    border.width: 1
                    border.color: cloneDescField.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: cloneOptsCol.implicitHeight + 16
                radius: 7
                color: dlg.editorColors.bg
                border.width: 1
                border.color: dlg.editorColors.border
                ColumnLayout {
                    id: cloneOptsCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 4
                    Text {
                        text: dlg.tr("studio.profiles.cloneIncludeHeading", null, "ÉLÉMENTS À INCLURE DANS LE CLONE")
                        color: dlg.editorColors.muted
                        font.pixelSize: 11
                        font.bold: true
                    }
                    StudioSwitch {
                        id: cloneLayoutSwitch
                        objectName: "profileCloneIncludeLayout"
                        Layout.fillWidth: true
                        text: dlg.tr("studio.profiles.cloneLayout", null, "Pages, widgets et réglages (dashboard.json + studio.ini)")
                        checked: true
                    }
                    StudioSwitch {
                        id: cloneTwitchSwitch
                        objectName: "profileCloneIncludeTwitch"
                        Layout.fillWidth: true
                        text: dlg.tr("studio.profiles.cloneTwitch", null, "Comptes Twitch et favoris (permissions privées 600 conservées)")
                        checked: true
                    }
                    StudioSwitch {
                        id: cloneObsSwitch
                        objectName: "profileCloneIncludeObs"
                        Layout.fillWidth: true
                        text: dlg.tr("studio.profiles.cloneObs", null, "Configuration OBS WebSocket (chmod 600 conservé)")
                        checked: true
                    }
                    StudioSwitch {
                        id: clonePlaylistsSwitch
                        objectName: "profileCloneIncludePlaylists"
                        Layout.fillWidth: true
                        text: dlg.tr("studio.profiles.clonePlaylists", null, "Playlists musicales gérées")
                        checked: true
                    }
                }
            }

            StudioSwitch {
                id: cloneSwitchToggle
                Layout.fillWidth: true
                text: dlg.tr("studio.profiles.cloneSwitchNow", null, "Basculer immédiatement sur le profil cloné")
                checked: true
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }
                StudioButton { text: dlg.tr("studio.profiles.cancel", null, "Annuler"); onClicked: dlg.close() }
                StudioButton {
                    objectName: "profileCloneConfirmButton"
                    highlighted: true
                    text: dlg.tr("studio.profiles.cloneConfirm", null, "Cloner le profil")
                    enabled: !!dlg.profileManager && !dlg.profileManager.busy && dlg.cloneSourceId.length > 0 && cloneNameField.text.trim().length > 0
                    onClicked: {
                        dlg.profileManager.cloneProfile(
                            dlg.cloneSourceId,
                            cloneNameField.text.trim(),
                            cloneDescField.text.trim(),
                            {
                                layout: cloneLayoutSwitch.checked,
                                twitch: cloneTwitchSwitch.checked,
                                obs: cloneObsSwitch.checked,
                                playlists: clonePlaylistsSwitch.checked
                            },
                            cloneSwitchToggle.checked
                        )
                        dlg.close()
                    }
                }
            }
        }

        // MODE 3: MANAGE PROFILES
        ColumnLayout {
            visible: dlg.mode === "manage"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            ScrollView {
                id: manageScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: manageBar
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: manageScroll
                    x: manageScroll.width - width
                    y: manageScroll.topPadding
                    height: manageScroll.availableHeight
                    z: 5
                    visible: canScroll
                    padding: 0
                    policy: ScrollBar.AsNeeded
                    width: 5
                    minimumSize: 0.14
                    Timer {
                        id: manageHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: manageBar.scrollingRecent = false
                    }
                    onPositionChanged: {
                        if (canScroll) {
                            scrollingRecent = true
                            manageHideTimer.restart()
                        }
                    }
                    contentItem: Rectangle {
                        implicitWidth: 5
                        implicitHeight: 24
                        radius: 2
                        color: manageBar.pressed ? dlg.editorColors.accent : dlg.editorColors.muted
                        opacity: !manageBar.shown ? 0.0 : manageBar.pressed ? 0.68 : manageBar.hovered ? 0.50 : 0.30
                        Behavior on opacity { NumberAnimation { duration: manageBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                    }
                    background: Item {}
                }

                ColumnLayout {
                    width: Math.max(0, manageScroll.availableWidth - (manageBar.canScroll ? 10 : 0))
                    spacing: 8

                    Repeater {
                        model: dlg.profilesList
                        delegate: Rectangle {
                            id: pCard
                            required property var modelData
                            readonly property bool isActive: modelData.id === dlg.activeProfileId
                            readonly property bool isEditing: dlg.editingProfileId === modelData.id
                            readonly property bool confirmingDelete: dlg.confirmDeleteId === modelData.id
                            objectName: "profileManageCard_" + modelData.id
                            Layout.fillWidth: true
                            implicitHeight: pCardCol.implicitHeight + 24
                            radius: 10
                            color: isActive ? dlg.editorColors.selected : dlg.editorColors.bg
                            border.width: isActive ? 2 : 1
                            border.color: isActive ? dlg.editorColors.accent : dlg.editorColors.border

                            ColumnLayout {
                                id: pCardCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                                spacing: 8

                                // Normal display row
                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: !pCard.isEditing
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8
                                            Text {
                                                text: pCard.modelData.name
                                                color: dlg.editorColors.text
                                                font.pixelSize: 15
                                                font.bold: true
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                            Rectangle {
                                                visible: pCard.isActive
                                                implicitWidth: actLabel.implicitWidth + 12
                                                implicitHeight: 20
                                                radius: 10
                                                color: dlg.editorColors.accent
                                                Text {
                                                    id: actLabel
                                                    anchors.centerIn: parent
                                                    text: dlg.tr("studio.profiles.activeBadge", null, "Actif")
                                                    color: dlg.editorColors.onAccent
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: dlg._profileSummary(pCard.modelData)
                                            color: pCard.isActive ? dlg.editorColors.accentText : dlg.editorColors.muted
                                            font.pixelSize: 13
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            visible: !!(pCard.modelData.description && pCard.modelData.description.length > 0)
                                            text: pCard.modelData.description || ""
                                            color: dlg.editorColors.muted
                                            font.pixelSize: 12
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    RowLayout {
                                        spacing: 6
                                        StudioButton {
                                            visible: !pCard.isActive
                                            primary: true
                                            text: dlg.tr("studio.profiles.activate", null, "Activer")
                                            enabled: !!dlg.profileManager && !dlg.profileManager.busy
                                            onClicked: {
                                                dlg.profileManager.switchProfile(pCard.modelData.id)
                                                dlg.close()
                                            }
                                        }
                                        StudioButton {
                                            text: dlg.tr("studio.profiles.rename", null, "Renommer")
                                            enabled: !!dlg.profileManager && !dlg.profileManager.busy
                                            onClicked: {
                                                dlg.confirmDeleteId = ""
                                                dlg.editingProfileId = pCard.modelData.id
                                                renameNameField.text = pCard.modelData.name
                                                renameDescField.text = pCard.modelData.description || ""
                                                Qt.callLater(function() { renameNameField.forceActiveFocus(); renameNameField.selectAll() })
                                            }
                                        }
                                        StudioButton {
                                            text: dlg.tr("studio.profiles.clone", null, "Cloner")
                                            enabled: !!dlg.profileManager && !dlg.profileManager.busy
                                            onClicked: dlg.openClone(pCard.modelData.id)
                                        }
                                        StudioButton {
                                            objectName: "profileDeleteBtn_" + pCard.modelData.id
                                            text: pCard.confirmingDelete ? dlg.tr("studio.profiles.confirmDelete", null, "Confirmer ?") : dlg.tr("studio.profiles.deleteShort", null, "Suppr.")
                                            highlighted: pCard.confirmingDelete
                                            enabled: !!dlg.profileManager && !dlg.profileManager.busy && dlg.profilesList.length > 1
                                            onClicked: {
                                                if (!pCard.confirmingDelete) {
                                                    dlg.confirmDeleteId = pCard.modelData.id
                                                } else {
                                                    dlg.confirmDeleteId = ""
                                                    dlg.profileManager.deleteProfile(pCard.modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }

                                // Inline rename form
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: pCard.isEditing
                                    spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        TextField {
                                            id: renameNameField
                                            Layout.fillWidth: true
                                            implicitHeight: 32
                                            placeholderText: dlg.tr("studio.profiles.nameLabel", null, "Nom du profil")
                                            color: dlg.editorColors.text
                                            selectionColor: dlg.editorColors.accent
                                            selectedTextColor: dlg.editorColors.onAccent
                                            font.pixelSize: 13
                                            maximumLength: 64
                                            selectByMouse: true
                                            leftPadding: 8; rightPadding: 8
                                            background: Rectangle {
                                                radius: 5
                                                color: dlg.editorColors.bg
                                                border.width: 1
                                                border.color: renameNameField.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
                                            }
                                        }
                                        StudioButton {
                                            highlighted: true
                                            text: dlg.tr("studio.profiles.save", null, "Enregistrer")
                                            enabled: renameNameField.text.trim().length > 0
                                            onClicked: {
                                                dlg.profileManager.renameProfile(pCard.modelData.id, renameNameField.text.trim(), renameDescField.text.trim())
                                                dlg.editingProfileId = ""
                                            }
                                        }
                                        StudioButton {
                                            text: dlg.tr("studio.profiles.cancel", null, "Annuler")
                                            onClicked: dlg.editingProfileId = ""
                                        }
                                    }
                                    TextField {
                                        id: renameDescField
                                        Layout.fillWidth: true
                                        implicitHeight: 30
                                        placeholderText: dlg.tr("studio.profiles.descLabel", null, "Description (facultatif)")
                                        placeholderTextColor: dlg.editorColors.muted
                                        color: dlg.editorColors.text
                                        selectionColor: dlg.editorColors.accent
                                        selectedTextColor: dlg.editorColors.onAccent
                                        font.pixelSize: 12
                                        maximumLength: 200
                                        selectByMouse: true
                                        leftPadding: 8; rightPadding: 8
                                        background: Rectangle {
                                            radius: 5
                                            color: dlg.editorColors.bg
                                            border.width: 1
                                            border.color: renameDescField.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    Layout.fillWidth: true
                    text: dlg.tr("studio.profiles.manageFooter", null, "Chaque profil conserve ses propres pages, widgets, comptes Twitch/OBS, favoris et playlists.")
                    color: dlg.editorColors.muted
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                StudioButton {
                    objectName: "profileManageCloseButton"
                    text: dlg.tr("studio.profiles.close", null, "Fermer")
                    onClicked: dlg.close()
                }
            }
        }
    }
}
