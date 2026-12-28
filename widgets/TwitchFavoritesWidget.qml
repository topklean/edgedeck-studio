import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import "../modules/twitch" as Twitch
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "../core/LayoutOptions.js" as Options
import "../modules/twitch/FavoriteView.js" as View

// A view only: no player, process, timer or persisted copy of the favorites.
Rectangle {
    id: root
    required property var favorites
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property string label: ""
    property bool activePage: false
    property bool preview: false
    // Explicit Studio editor, separate from the passive canvas preview.
    property bool managementMode: false
    property var navigation: null
    property var twitchAccount: null
    property string twitchAccountId: ""
    readonly property var resolvedAccount: {
        if (twitchAccount) twitchAccount.revision
        if (!twitchAccount) return null
        if (typeof twitchAccount.effectiveAccount === "function")
            return twitchAccount.effectiveAccount(twitchAccountId)
        return twitchAccount.info || null
    }
    readonly property bool needsAccountSelection: !managementMode && !!twitchAccount && twitchAccount.accountCount > 1 && !resolvedAccount
    property bool initialized: false
    property var registeredService: null
    property bool registeredCollector: false
    property string feedback: ""
    property string preferencesJson: "{}"
    signal preferencesRequested(string value)
    readonly property var prefs: JSON.parse(Options.favoritePreferences(preferencesJson))
    property bool editing: false
    property var chosen: []
    property string groupTarget: "ungrouped"
    property string profileChannel: ""
    readonly property bool canEdit: !preview && activePage && enabled && !!favorites && favorites.loaded && favorites.canUpdate()
    readonly property bool canDrag: canEdit && editing && !prefs.search.trim() && prefs.sort === "manual"
    function setPref(key, value) {
        if (preview || !activePage || !enabled) return
        const next = Object.assign({}, prefs); next[key] = value
        preferencesRequested(Options.favoritePreferences(JSON.stringify(next)))
    }
    function toggle(login) { chosen = chosen.includes(login) ? chosen.filter(c=>c!==login) : chosen.concat([login]) }
    function toggleGroup(group) { setPref("collapsed", prefs.collapsed.includes(group) ? prefs.collapsed.filter(g=>g!==group) : prefs.collapsed.concat([group])) }
    function mutate(action, payload) {
        if (!canEdit) return false
        feedback = ""
        return favorites.updateState(root, action, JSON.stringify(payload))
    }
    function dropFavorite(source, group, before) {
        if (!canDrag || !source) return false
        if (source.dragGroup) return before === null && source.dragGroup !== group && mutate("group_move", {group:source.dragGroup, before:group})
        const logins = chosen.includes(source.dragLogin) ? chosen : [source.dragLogin]
        if (!source.dragLogin || logins.includes(before)) return false
        return mutate("move_many", {logins:logins, group:group, before:before})
    }
    Connections {
        target: root.favorites
        function onOperationApplied(client, action, channel) {
            root.chosen = root.chosen.filter(c => root.favorites.channels.includes(c))
            if (client === root) root.chosen = []
            if (!root.favorites.groups.some(g=>g.id===root.groupTarget)) root.groupTarget="ungrouped"
        }
        function onStateSettled() { if (!root.preview) root.feedback = root.favorites.notice }
    }
    onActivePageChanged: {
        syncActive()
        if (!activePage) { editing = false; chosen = []; if(settings)settings.close(); if(confirmation)confirmation.close(); if(profile)profile.close() }
        else if (managementMode) editing = true
    }

    readonly property bool collect: !preview && activePage && !managementMode
    color: Tokens.widgetFill(theme, theme.panel, false)
    border.color: theme.border
    border.width: Tokens.widgetBorder(theme, 1, false)
    radius: Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    clip: true

    function syncActive() {
        if (!initialized) return
        const next = activePage && !preview ? favorites : null
        if (registeredService === next && registeredCollector === collect) return
        if (registeredService && typeof registeredService.detach === "function")
            registeredService.detach(root)
        registeredService = next
        registeredCollector = collect
        if (next && collect) next.setActive(root, true)
    }
    Component.onCompleted: { initialized = true; if (managementMode && activePage) editing = true; syncActive() }
    onCollectChanged: syncActive()
    onPreviewChanged: syncActive()
    onFavoritesChanged: {
        if (!initialized) return
        chosen = []
        feedback = ""
        groupTarget = "ungrouped"
        if (confirmation) confirmation.close()
        if (profile) profile.close()
        syncActive()
    }
    Component.onDestruction: {
        const owner = registeredService
        if (owner && typeof owner.detach === "function") owner.detach(root)
    }
    function shade(original, role) { return Tokens.shade(theme, original, role) }
    function profileAvatar(channel) { return preview || managementMode || !favorites ? "" : favorites.profileAvatar(channel) }
    function profileOffline(channel) { return !!favorites && favorites.profileOffline(channel) }
    function play(channel) {
        if (preview || managementMode || !activePage || !enabled || !favorites || !favorites.profileLive(channel)) return false
        const acctId = resolvedAccount && resolvedAccount.user_id ? resolvedAccount.user_id : ""
        if (!navigation || !navigation.playFavorite(channel, acctId)) {
            feedback = root.tr("twitch.favorites.playerUnavailable", null, "Lecteur Twitch absent ou occupé.")
            return false
        }
        feedback = ""
        return true
    }
    readonly property int controlHeight: 56
    readonly property int settingsFont: 18
    readonly property int settingsMargin: 16
    readonly property int nameFont: prefs.fontSize
    readonly property int detailFont: Math.max(11, nameFont - 3)
    readonly property int rowHeight: Math.max(Tokens.favoriteRowHeight + 8, nameFont + detailFont + 16)
    readonly property int headerHeight: Math.max(44, nameFont + 24)
    readonly property Item popupHost: Overlay.overlay || root
    function popupWidth(preferred) { return Math.max(1, Math.min(preferred, popupHost.width - 2 * settingsMargin)) }
    function popupHeight(preferred) { return Math.max(1, Math.min(preferred, popupHost.height - 2 * settingsMargin)) }

    component FavoriteButton: Twitch.DeckButton {
        page: root
        font.pixelSize: root.settingsFont
        implicitWidth: Math.max(50, contentItem.implicitWidth + 24)
        Layout.minimumWidth: 0
    }
    component FavoriteField: Basic.TextField {
        id: field
        implicitHeight: root.controlHeight
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        font.pixelSize: root.settingsFont
        padding: 10
        selectByMouse: true
        color: root.theme.text
        placeholderTextColor: root.theme.muted
        selectionColor: root.theme.accent
        selectedTextColor: root.shade("#091019", "bg")
        background: Rectangle {
            radius: Tokens.buttonRadius
            color: root.theme.surface
            border.color: field.activeFocus ? root.theme.accent : root.theme.border
            border.width: field.activeFocus ? 2 : 1
        }
    }
    component FavoriteCombo: Basic.ComboBox {
        id: combo
        implicitHeight: root.controlHeight
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        font.pixelSize: root.settingsFont
        leftPadding: 12
        rightPadding: 38
        contentItem: Text {
            text: combo.displayText
            font: combo.font
            color: combo.enabled ? root.theme.text : root.theme.muted
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        indicator: Text {
            x: combo.width - width - 12
            y: (combo.height - height) / 2
            text: combo.popup.visible ? "▴" : "▾"
            font.pixelSize: 20
            color: combo.enabled ? root.theme.text : root.theme.muted
        }
        background: Design.EdgeButtonFace {
            appearance: root.theme
            baseRadius: Tokens.buttonRadius
            normalColor: root.theme.surface
            filledColor: root.theme.surface
            pressedColor: root.theme.border
            pressed: combo.down
            focused: combo.activeFocus || combo.popup.visible
            strokeWidth: focused ? 2 : 1
            strokeColor: focused ? root.theme.accent : root.theme.border
        }
        delegate: Basic.ItemDelegate {
            id: option
            required property int index
            width: Math.max(0, combo.popup.availableWidth)
            implicitHeight: root.controlHeight
            height: implicitHeight
            padding: 10
            highlighted: combo.highlightedIndex === index
            text: combo.model && option.index < combo.model.length ? (combo.textRole ? combo.model[option.index][combo.textRole] : combo.model[option.index]) : ""
            contentItem: Text {
                text: option.text
                font: combo.font
                color: root.theme.text
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            background: Rectangle {
                color: option.highlighted || option.down ? root.theme.border : root.theme.surface
                border.color: root.theme.accent
                border.width: option.highlighted || option.index === combo.currentIndex ? 1 : 0
                radius: Tokens.compactRadius
            }
        }
        popup: Basic.Popup {
            popupType: Popup.Item
            margins: root.settingsMargin
            y: combo.height
            width: combo.width
            padding: 1
            height: Math.min(combo.count * root.controlHeight + 2, root.popupHeight(480))
            contentItem: ListView {
                clip: true
                model: combo.delegateModel
                currentIndex: combo.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: FavoriteScrollIndicator {}
            }
            background: Rectangle { color: root.theme.panel; border.color: root.theme.border; radius: Tokens.menuRadius }
        }
    }
    component FavoriteLabel: Text {
        Layout.fillWidth: true
        color: root.theme.muted
        font.pixelSize: root.settingsFont
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }
    component FavoriteScrollIndicator: Basic.ScrollIndicator {
        implicitWidth: 6
        contentItem: Rectangle { implicitWidth: 6; radius: 3; color: root.theme.muted; opacity: 0.8 }
    }
    component FavoritePopupFace: Rectangle {
        color: root.theme.panel
        border.color: root.theme.border
        radius: Tokens.settingsRadius
    }
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: root.border.width
        radius: Math.max(0, root.radius - root.border.width)
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 6; spacing: 4
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: root.label || root.tr("twitch.favorites.title", null, "Favoris Twitch"); color: root.theme.text; font.bold: true; font.pixelSize: Math.max(15, root.nameFont); elide: Text.ElideRight; textFormat: Text.PlainText }
            FavoriteButton { Layout.preferredHeight: 40; visible: !root.preview && !root.managementMode; text: root.editing ? root.tr("twitch.favorites.ok", null, "OK") : root.tr("twitch.favorites.edit", null, "Éditer"); enabled: root.activePage; onClicked: { root.editing = !root.editing; root.chosen = [] } }
            FavoriteButton { objectName: "favoriteSettingsOpen"; Layout.preferredHeight: 40; visible: !root.preview; text: root.managementMode ? root.tr("twitch.favorites.manageImport", null, "Organiser / importer") : "⋯"; enabled: root.activePage; onClicked: settings.open() }
        }
        Text {
            Layout.fillWidth: true
            readonly property string accountPrefix: root.resolvedAccount && root.resolvedAccount.login ? "@" + root.resolvedAccount.login + " · " : ""
            text: root.needsAccountSelection ? root.tr("twitch.favorites.selectAccount", null, "Sélectionne un compte Twitch dans Studio") : !root.favorites || !root.favorites.stateAvailable ? root.tr("twitch.favorites.unavailable", null, "Favoris indisponibles") : root.feedback || (!root.favorites.loaded ? (root.preview ? accountPrefix + root.tr("twitch.favorites.cacheNotLoaded", null, "Cache non chargé") : root.favorites.notice) : accountPrefix + root.tr("twitch.favorites.count", { count: root.favorites.channels.length }, root.favorites.channels.length + " favori(s)") + (root.preview ? root.tr("twitch.favorites.cacheSuffix", null, " · cache") : ""))
            color: root.theme.muted; font.pixelSize: Math.max(12, root.detailFont); elide: Text.ElideRight; textFormat: Text.PlainText
        }
        FavoriteButton { visible: root.managementMode && !root.preview && !!root.favorites && !root.favorites.loaded; Layout.fillWidth: true; text: root.tr("twitch.favorites.loadLocal", null, "Charger les favoris locaux"); enabled: !!root.favorites && root.favorites.canUpdate(); onClicked: root.favorites.ensureLoaded() }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; spacing: 3; boundsBehavior: Flickable.StopAtBounds
            interactive: !root.preview
            readonly property int columns: root.prefs.mode === "grid" ? Math.max(1, Math.floor(width / (145 + Math.max(0, root.nameFont - 14) * 9))) : 1
            readonly property var computedEntries: !root.favorites ? [] : View.entries(root.favorites.groups, root.favorites.favoriteRows, root.favorites.profiles, root.favorites.profileStatusValid, root.prefs, root.editing, columns)
            property var displayEntries: []
            function syncEntries() {
                // Avoid resetting scroll/drag on avatar-only or identical status updates.
                if (JSON.stringify(computedEntries) !== JSON.stringify(displayEntries)) displayEntries = computedEntries
            }
            onComputedEntriesChanged: syncEntries()
            Component.onCompleted: syncEntries()
            model: displayEntries
            delegate: Item {
                id: entry
                required property var modelData
                width: list.width; height: modelData.header ? root.headerHeight : root.rowHeight
                RowLayout {
                    anchors.fill: parent; visible: entry.modelData.header
                    FavoriteButton {
                        Layout.fillWidth: true
                        Layout.fillHeight: true; Layout.preferredHeight: root.headerHeight
                        font.pixelSize: root.nameFont + 2
                        text: (root.prefs.collapsed.includes(entry.modelData.group) && !root.editing ? "▸ " : "▾ ") + (entry.modelData.title || "") + " (" + (entry.modelData.count || 0) + ")"
                        enabled: !root.preview && !root.editing
                        onClicked: root.toggleGroup(entry.modelData.group)
                    }
                    FavoriteButton { Layout.preferredHeight: 40; visible: root.editing; text: "⋯"; enabled: root.canEdit; onClicked: { root.groupTarget = entry.modelData.group; settings.open() } }
                    Item {
                        Layout.preferredWidth: 24; Layout.fillHeight: true; visible: root.canDrag
                        Text { anchors.centerIn: parent; text: "↕"; color: root.theme.text }
                        Item { id: groupGhost; property string dragGroup: entry.modelData.group; property string dragLogin: ""; width: 1; height: 1; Drag.active: groupHandle.drag.active; Drag.keys: ["favorite-group"]; Drag.source: groupGhost }
                        MouseArea { id: groupHandle; anchors.fill: parent; preventStealing: true; drag.target: groupGhost; onReleased: { groupGhost.Drag.drop(); groupGhost.x=0; groupGhost.y=0 } }
                    }
                }
                DropArea { anchors.fill: parent; enabled: entry.modelData.header && root.canDrag; keys: ["favorite-row","favorite-group"]; onDropped: drop => { if(root.dropFavorite(drop.source,entry.modelData.group,null)) drop.acceptProposedAction() } }
                RowLayout {
                    anchors.fill: parent; visible: !entry.modelData.header; spacing: 3
                    Repeater {
                        model: entry.modelData.cells
                        Rectangle {
                            id: row
                            required property string modelData
                            Layout.preferredWidth: (list.width - 3*(list.columns-1))/list.columns; Layout.fillHeight: true
                            readonly property bool live: !!root.favorites && root.favorites.profileLive(modelData)
                            readonly property bool offline: root.profileOffline(modelData)
                            readonly property var info: root.favorites && Object.prototype.hasOwnProperty.call(root.favorites.profiles, modelData) ? root.favorites.profiles[modelData] : ({})
                            radius: Tokens.compactRadius; color: root.theme.surface
                            border.color: root.theme.accent; border.width: root.chosen.includes(modelData) ? 1 : 0
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 4; spacing: 5
                                Twitch.ProfileAvatar { page: root; channel: row.modelData; Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                                    Text { Layout.fillWidth: true; text: root.favorites ? root.favorites.profileName(row.modelData) : ""; color: root.theme.text; font.pixelSize: root.nameFont; elide: Text.ElideRight; textFormat: Text.PlainText }
                                    Text { Layout.fillWidth: true; text: row.live ? (root.tr("twitch.favorites.live", null, "Direct") + (row.info.category ? " · " + row.info.category : "") + (Number.isFinite(row.info.viewers) ? root.tr("twitch.favorites.viewersShort", { count: row.info.viewers }, " · " + row.info.viewers + " spect.") : "")) : row.offline ? root.tr("twitch.favorites.offline", null, "Hors ligne") : root.tr("twitch.favorites.unknownStatus", null, "Statut inconnu"); color: row.live ? Tokens.liveColor : root.theme.muted; font.pixelSize: root.detailFont; elide: Text.ElideRight; textFormat: Text.PlainText }
                                }
                                Item {
                                    Layout.preferredWidth: 24; Layout.fillHeight: true; visible: root.canDrag
                                    Text { anchors.centerIn: parent; text: "↕"; color: root.theme.text }
                                    Item { id: rowGhost; property string dragLogin: row.modelData; property string dragGroup: ""; width: 1; height: 1; Drag.active: rowHandle.drag.active; Drag.keys: ["favorite-row"]; Drag.source: rowGhost }
                                    MouseArea { id: rowHandle; anchors.fill: parent; preventStealing: true; drag.target: rowGhost; onReleased: { rowGhost.Drag.drop(); rowGhost.x=0; rowGhost.y=0 } }
                                }
                            }
                            MouseArea { anchors.left:parent.left; anchors.top:parent.top; anchors.bottom:parent.bottom; anchors.right:parent.right; anchors.rightMargin:root.canDrag ? 30 : 0; enabled: !root.preview && root.activePage; onClicked: { if(root.editing) root.toggle(row.modelData); else if(row.live) root.play(row.modelData); else {root.profileChannel=row.modelData; profile.open()} } }
                            DropArea { anchors.fill: parent; enabled: root.canDrag; keys:["favorite-row"]; onDropped: drop => { if(root.dropFavorite(drop.source,entry.modelData.group,row.modelData)) drop.acceptProposedAction() } }
                        }
                    }
                    Item { Layout.fillWidth: true; visible: entry.modelData.cells.length < list.columns }
                }
            }
        }
        }
    }
    Popup {
        id: settings
        objectName: "favoriteSettings"
        parent: root.popupHost
        anchors.centerIn: parent
        width: root.popupWidth(root.editing ? 960 : 720)
        height: root.popupHeight(root.editing ? root.popupHost.height : controls.implicitHeight + heading.implicitHeight + closeButton.implicitHeight + 4 * root.settingsMargin)
        popupType: Popup.Item
        margins: root.settingsMargin
        onAboutToHide: { modeBox.popup.close(); sortBox.popup.close(); statusBox.popup.close(); groupBox.popup.close() }
        modal: true; focus: true; padding: root.settingsMargin; clip: true
        background: FavoritePopupFace {}
        contentItem: ColumnLayout {
            spacing: root.settingsMargin
            Text {
                id: heading
                Layout.fillWidth: true
                text: root.editing ? root.tr("twitch.favorites.organizeTitle", null, "Organiser les favoris") : root.tr("twitch.favorites.filtersTitle", null, "Filtres et affichage")
                color: root.theme.text; font.pixelSize: 24; font.bold: true
                elide: Text.ElideRight; textFormat: Text.PlainText
            }
            Flickable {
                id: settingsScroll
                objectName: "favoriteSettingsScroll"
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0
                contentWidth: width; contentHeight: controls.implicitHeight; clip: true
                flickableDirection: Flickable.VerticalFlick; boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: FavoriteScrollIndicator {}
                ColumnLayout {
                    id: controls; width: settingsScroll.width; spacing: 12
                    FavoriteLabel { text:root.favorites ? root.favorites.notice : root.tr("twitch.favorites.unavailable", null, "Favoris indisponibles") }
                    FavoriteField { objectName: "favoriteSearch"; Layout.fillWidth:true; placeholderText:root.tr("twitch.favorites.searchPlaceholder", null, "Rechercher chaîne / groupe"); maximumLength:120; text:root.prefs.search; onEditingFinished:root.setPref("search",text) }
                    FavoriteLabel { text: root.tr("twitch.favorites.fontSize", { size: root.nameFont }, "Taille du texte : " + root.nameFont + " px") }
                    RowLayout {
                        Layout.fillWidth: true
                        FavoriteButton { Layout.fillWidth: true; text: "−"; enabled: root.nameFont > 12; onClicked: root.setPref("fontSize", root.nameFont - 1) }
                        FavoriteButton { Layout.fillWidth: true; text: "+"; enabled: root.nameFont < 32; onClicked: root.setPref("fontSize", root.nameFont + 1) }
                    }
                    FavoriteLabel { text: root.tr("twitch.favorites.display", null, "Affichage") }
                    FavoriteCombo { id: modeBox; objectName: "favoriteMode"; Layout.fillWidth:true; model:[root.tr("studio.favoriteProps.modeList", null, "Liste"),root.tr("studio.favoriteProps.modeGrid", null, "Grille")]; currentIndex:root.prefs.mode==="grid"?1:0; onActivated:root.setPref("mode",currentIndex===1?"grid":"list") }
                    FavoriteLabel { text: root.tr("twitch.favorites.sort", null, "Tri") }
                    FavoriteCombo { id: sortBox; Layout.fillWidth:true; model:[root.tr("studio.favoriteProps.sortManual", null, "Manuel"),root.tr("studio.favoriteProps.sortName", null, "Alphabétique"),root.tr("studio.favoriteProps.sortAudience", null, "Audience"),root.tr("studio.favoriteProps.sortLive", null, "Direct")]; currentIndex:["manual","name","audience","live"].indexOf(root.prefs.sort); onActivated:root.setPref("sort",["manual","name","audience","live"][currentIndex]) }
                    FavoriteLabel { text: root.tr("twitch.favorites.status", null, "Statut") }
                    FavoriteCombo { id: statusBox; Layout.fillWidth:true; model:[root.tr("studio.favoriteProps.filterAll", null, "Tous"),root.tr("studio.favoriteProps.filterLive", null, "Direct"),root.tr("studio.favoriteProps.filterOffline", null, "Hors ligne"),root.tr("studio.favoriteProps.filterUnknown", null, "Inconnu")]; currentIndex:["all","live","offline","unknown"].indexOf(root.prefs.filter); enabled:!root.editing; onActivated:root.setPref("filter",["all","live","offline","unknown"][currentIndex]) }
                    FavoriteLabel { visible:root.editing; text:root.canDrag ? root.tr("twitch.favorites.dragHint", null, "Glisser avec ↕ pour déplacer") : root.tr("twitch.favorites.dragRequirement", null, "Tri manuel sans recherche pour glisser") }
                    FavoriteButton { visible:root.editing; Layout.fillWidth:true; text:root.tr("twitch.settings.importFollows", null, "Importer les chaînes suivies"); enabled:root.canEdit && !!root.twitchAccount && !root.twitchAccount.busy && !root.twitchAccount.changing && !!root.resolvedAccount && root.resolvedAccount.connected === true && root.resolvedAccount.follows === true; onClicked: if (root.resolvedAccount && root.resolvedAccount.user_id) root.favorites.updateState(root,"import",root.resolvedAccount.user_id) }
                    FavoriteField { id: loginInput; visible:root.editing; Layout.fillWidth:true; placeholderText:root.tr("twitch.settings.loginPlaceholder", null, "Pseudo ou URL Twitch") }
                    FavoriteButton { visible:root.editing; Layout.fillWidth:true; text:root.tr("twitch.favorites.addFavorite", null, "Ajouter un favori"); enabled:root.canEdit && loginInput.text.trim().length>0; onClicked: { if(root.mutate("add_local",{login:loginInput.text})) loginInput.clear() } }
                    FavoriteCombo { id: groupBox; visible:root.editing; Layout.fillWidth:true; model:root.favorites ? root.favorites.groups : []; textRole:"name"; valueRole:"id"; currentIndex:!root.favorites ? -1 : root.favorites.groups.findIndex(g=>g.id===root.groupTarget); onActivated:root.groupTarget=currentValue }
                    RowLayout {
                        visible: root.editing; Layout.fillWidth: true
                        FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.groupMoveUp", null, "Groupe vers le haut"); enabled:root.canEdit && groupBox.currentIndex>0; onClicked:root.mutate("group_move",{group:root.groupTarget,before:root.favorites.groups[groupBox.currentIndex-1].id}) }
                        FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.groupMoveDown", null, "Groupe vers le bas"); enabled:root.canEdit && groupBox.currentIndex>=0 && groupBox.currentIndex<root.favorites.groups.length-1; onClicked:root.mutate("group_move",{group:root.groupTarget,before:groupBox.currentIndex+2<root.favorites.groups.length?root.favorites.groups[groupBox.currentIndex+2].id:null}) }
                    }
                    FavoriteField { id: groupName; visible:root.editing; Layout.fillWidth:true; placeholderText:root.tr("twitch.favorites.groupNamePlaceholder", null, "Nom du groupe"); maximumLength:80 }
                    RowLayout {
                        visible: root.editing; Layout.fillWidth: true
                        FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.createGroup", null, "Créer le groupe"); enabled:root.canEdit && groupName.text.trim().length>0; onClicked:if(root.mutate("group_create",{name:groupName.text}))groupName.clear() }
                        FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.renameGroup", null, "Renommer le groupe"); enabled:root.canEdit && root.groupTarget!=="ungrouped" && groupName.text.trim().length>0; onClicked:root.mutate("group_rename",{group:root.groupTarget,name:groupName.text}) }
                    }
                    FavoriteButton { visible:root.editing; Layout.fillWidth:true; text:root.tr("twitch.favorites.deleteGroup", null, "Supprimer le groupe (sans perte)"); enabled:root.canEdit && root.groupTarget!=="ungrouped"; onClicked: { confirmation.action="group_delete"; confirmation.payload={group:root.groupTarget}; confirmation.open() } }
                    FavoriteButton { visible:root.editing; Layout.fillWidth:true; text:root.tr("twitch.favorites.moveHere", { count: root.chosen.length }, "Déplacer ici ("+root.chosen.length+")"); enabled:root.canEdit && root.chosen.length>0; onClicked:root.mutate("move_many",{group:root.groupTarget,logins:root.chosen,before:null}) }
                    FavoriteButton { visible:root.editing; Layout.fillWidth:true; text:root.tr("twitch.favorites.removeSelection", { count: root.chosen.length }, "Retirer la sélection ("+root.chosen.length+")"); enabled:root.canEdit && root.chosen.length>0; onClicked:{confirmation.action="remove_many";confirmation.payload={logins:root.chosen.slice()};confirmation.open()} }
                }
            }
            FavoriteButton {
                id: closeButton
                objectName: "favoriteSettingsClose"
                Layout.fillWidth: true
                text: root.tr("twitch.favorites.close", null, "Fermer")
                onClicked: settings.close()
            }
        }
    }
    Dialog {
        id: confirmation; title:root.tr("twitch.favorites.confirmTitle", null, "Confirmer"); modal:true; focus:true; parent:root.popupHost; anchors.centerIn:parent; width:root.popupWidth(600); padding:root.settingsMargin
        background: FavoritePopupFace {}
        header: Text { text:confirmation.title; color:root.theme.text; font.pixelSize:20; font.bold:true; padding:root.settingsMargin; textFormat:Text.PlainText }
        property string action:""; property var payload:({})
        footer: RowLayout {
            FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.cancel", null, "Annuler"); onClicked:confirmation.reject() }
            FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.confirmTitle", null, "Confirmer"); onClicked:confirmation.accept() }
        }
        contentItem: Text { text:confirmation.action==="group_delete"?root.tr("twitch.favorites.confirmGroupDelete", null, "Transférer les favoris vers Non classés ?"):root.tr("twitch.favorites.confirmRemoveMany", null, "Retirer les favoris sélectionnés localement ?"); wrapMode:Text.WordWrap; color:root.theme.text; font.pixelSize:root.settingsFont; textFormat:Text.PlainText }
        onAccepted: { if(root.mutate(action,payload) && action==="group_delete") root.groupTarget="ungrouped" }
    }
    Dialog {
        id: profile; title:root.favorites ? root.favorites.profileName(root.profileChannel) : ""; modal:true; focus:true; parent:root.popupHost; anchors.centerIn:parent; width:root.popupWidth(600); padding:root.settingsMargin
        background: FavoritePopupFace {}
        header: Text { text:profile.title; color:root.theme.text; font.pixelSize:20; font.bold:true; padding:root.settingsMargin; elide:Text.ElideRight; textFormat:Text.PlainText }
        footer: FavoriteButton { text:root.tr("twitch.favorites.close", null, "Fermer"); onClicked:profile.close() }
        contentItem: ColumnLayout {
            Twitch.ProfileAvatar { page:root; channel:root.profileChannel; Layout.preferredWidth:48; Layout.preferredHeight:48 }
            Text { text:"@"+root.profileChannel; color:root.theme.text; font.pixelSize:root.settingsFont; textFormat:Text.PlainText }
            Text { text:root.profileOffline(root.profileChannel)?root.tr("twitch.favorites.offline", null, "Hors ligne"):root.tr("twitch.favorites.unknownStatus", null, "Statut inconnu"); color:root.theme.muted; font.pixelSize:root.settingsFont }
            FavoriteButton { Layout.fillWidth:true; text:root.tr("twitch.favorites.openOnTwitch", null, "Ouvrir sur Twitch"); onClicked:if(/^[a-z0-9_]{1,25}$/.test(root.profileChannel))Qt.openUrlExternally("https://www.twitch.tv/"+root.profileChannel) }
        }
    }
}
