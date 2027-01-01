import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

Popup {
    id: dlg
    objectName: "studioProfileTransferDialog"
    property var studioThemeScope: null
    property real popupZoom: 1
    readonly property real uiScale: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1))
    readonly property var editorColors: studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(dlg)
    property var profileManager: null
    property var i18n: null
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

    property string mode: "copy" // "copy" | "move"
    property string activeSection: "pages" // "pages" | "widgets" | "accounts" | "playlists" | "settings"
    property string sourceId: ""
    property string targetId: ""
    property string widgetSourcePageFilter: ""
    property string targetPageId: ""

    property var sourceInventory: null
    property var targetInventory: null

    property var selectedPages: []
    property var selectedWidgets: []
    property var selectedTwitch: []
    property bool includeObs: false
    property var selectedPlaylists: []
    property bool copySettings: false

    property string feedbackText: ""
    property bool feedbackError: false
    property var feedbackWarnings: []

    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(Math.round(760 * uiScale), Math.max(360, (Overlay.overlay ? Overlay.overlay.width : 960) - 36))
    height: Math.min(Math.round(640 * uiScale), Math.max(320, (Overlay.overlay ? Overlay.overlay.height : 760) - 36))
    padding: 0

    readonly property var profilesList: {
        if (!profileManager) return []
        profileManager.revision
        return profileManager.profiles || []
    }
    readonly property var targetProfilesList: profilesList.filter(p => p && p.id !== sourceId)
    readonly property int totalSelectedCount: selectedPages.length + selectedWidgets.length + selectedTwitch.length + (includeObs ? 1 : 0) + selectedPlaylists.length + (copySettings ? 1 : 0)
    readonly property string targetName: {
        for (let i = 0; i < profilesList.length; ++i) {
            if (profilesList[i] && profilesList[i].id === targetId) return profilesList[i].name
        }
        return ""
    }
    readonly property var filteredSourceWidgets: {
        const list = sourceInventory && Array.isArray(sourceInventory.widgets) ? sourceInventory.widgets : []
        if (!widgetSourcePageFilter) return list
        return list.filter(w => w && w.pid === widgetSourcePageFilter)
    }
    readonly property bool moveLeavesNoPages: {
        if (mode !== "move" || !sourceInventory || !Array.isArray(sourceInventory.pages)) return false
        return sourceInventory.pages.length > 0 && selectedPages.length >= sourceInventory.pages.length
    }

    function _toggleInArray(arr, val) {
        const copy = arr ? arr.slice() : []
        const idx = copy.indexOf(val)
        if (idx >= 0) copy.splice(idx, 1)
        else copy.push(val)
        return copy
    }

    function _clearSelections() {
        selectedPages = []
        selectedWidgets = []
        selectedTwitch = []
        includeObs = false
        selectedPlaylists = []
        copySettings = false
        widgetSourcePageFilter = ""
        feedbackText = ""
        feedbackError = false
        feedbackWarnings = []
    }

    function _ensureDistinctTarget() {
        if (targetId && targetId !== sourceId && profilesList.some(p => p.id === targetId)) return
        for (let i = 0; i < profilesList.length; ++i) {
            if (profilesList[i].id !== sourceId) {
                targetId = profilesList[i].id
                return
            }
        }
        targetId = ""
    }

    function _requestInventories() {
        if (!profileManager) return
        sourceInventory = null
        targetInventory = null
        if (sourceId) profileManager.inspectProfile(sourceId)
        if (targetId && targetId !== sourceId) profileManager.inspectProfile(targetId)
    }

    // preset: { section?, sourceId?, pages?, widgets?, mode? }
    function openTransfer(preset) {
        const opts = preset || ({})
        _clearSelections()
        mode = opts.mode === "move" ? "move" : "copy"
        activeSection = opts.section || "pages"
        sourceId = opts.sourceId || (profileManager ? profileManager.activeProfileId : "")
        if (!sourceId && profilesList.length > 0) sourceId = profilesList[0].id
        _ensureDistinctTarget()
        if (Array.isArray(opts.pages)) selectedPages = opts.pages.slice()
        if (Array.isArray(opts.widgets)) selectedWidgets = opts.widgets.slice()
        targetPageId = ""
        open()
        _requestInventories()
    }

    function swapProfiles() {
        if (!sourceId || !targetId || sourceId === targetId) return
        const oldSrc = sourceId
        sourceId = targetId
        targetId = oldSrc
        _clearSelections()
        targetPageId = ""
        _requestInventories()
    }

    function executeTransfer() {
        if (!profileManager || !sourceId || !targetId || sourceId === targetId || totalSelectedCount === 0) return
        feedbackText = mode === "move"
            ? tr("studio.transfer.movingProgress", null, "Déplacement en cours…")
            : tr("studio.transfer.copyingProgress", null, "Copie en cours…")
        feedbackError = false
        feedbackWarnings = []
        profileManager.transferElements({
            sourceId: sourceId,
            targetId: targetId,
            mode: mode,
            pages: selectedPages,
            widgets: selectedWidgets,
            targetPageId: targetPageId,
            twitchAccounts: selectedTwitch,
            includeObs: includeObs,
            playlists: selectedPlaylists,
            copySettings: copySettings
        })
    }

    Connections {
        target: dlg.profileManager
        enabled: !!dlg.profileManager
        function onProfileInspected(pid, inv) {
            if (pid === dlg.sourceId) {
                dlg.sourceInventory = inv
            }
            if (pid === dlg.targetId) {
                dlg.targetInventory = inv
                const tpages = inv && Array.isArray(inv.pages) ? inv.pages : []
                if (!tpages.some(p => p.pid === dlg.targetPageId)) {
                    dlg.targetPageId = tpages.length > 0 ? tpages[0].pid : ""
                }
            }
        }
        function onTransferCompleted(ok, message, warnings, counts) {
            dlg.feedbackError = !ok
            dlg.feedbackText = message || (ok
                ? dlg.tr("studio.transfer.done", null, "Transfert terminé.")
                : dlg.tr("studio.transfer.failed", null, "Échec du transfert."))
            dlg.feedbackWarnings = Array.isArray(warnings) ? warnings : []
            if (ok) {
                dlg.selectedPages = []
                dlg.selectedWidgets = []
                dlg.selectedTwitch = []
                dlg.includeObs = false
                dlg.selectedPlaylists = []
                dlg.copySettings = false
                dlg._requestInventories()
            }
        }
    }

    // Styled checkbox row reused across all tabs.
    component TransferRow: Rectangle {
        id: rowCard
        property bool checked: false
        property string title: ""
        property string subtitle: ""
        property string badge: ""
        property bool disabledRow: false
        signal toggled()

        Layout.fillWidth: true
        implicitHeight: 50
        radius: 8
        color: rowCard.checked ? dlg.editorColors.selected
            : rowMa.containsMouse && !rowCard.disabledRow ? dlg.editorColors.hover : dlg.editorColors.surface
        border.width: rowCard.checked ? 2 : 1
        border.color: rowCard.checked ? dlg.editorColors.accent : dlg.editorColors.border
        opacity: rowCard.disabledRow ? 0.5 : 1.0

        MouseArea {
            id: rowMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: !rowCard.disabledRow
            cursorShape: Qt.PointingHandCursor
            onClicked: rowCard.toggled()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: 4
                color: rowCard.checked ? dlg.editorColors.accent : dlg.editorColors.bg
                border.width: 1
                border.color: rowCard.checked ? dlg.editorColors.accent : dlg.editorColors.border
                Text {
                    anchors.centerIn: parent
                    visible: rowCard.checked
                    text: "✓"
                    color: dlg.editorColors.onAccent
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: rowCard.title
                    color: rowCard.checked ? dlg.editorColors.accentText : dlg.editorColors.text
                    font.pixelSize: 14
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    visible: rowCard.subtitle.length > 0
                    text: rowCard.subtitle
                    color: rowCard.checked ? dlg.editorColors.accentText : dlg.editorColors.text
                    opacity: rowCard.checked ? 0.90 : 0.74
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            Rectangle {
                visible: rowCard.badge.length > 0
                implicitWidth: bTxt.implicitWidth + 12
                implicitHeight: 22
                radius: 11
                color: dlg.editorColors.bg
                border.width: 1
                border.color: rowCard.checked ? dlg.editorColors.accent : dlg.editorColors.border
                Text {
                    id: bTxt
                    anchors.centerIn: parent
                    text: rowCard.badge
                    color: rowCard.checked ? dlg.editorColors.accentText : dlg.editorColors.text
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }
    }

    Overlay.modal: Rectangle { color: "#80000000" }

    background: Rectangle {
        radius: Math.max(10, Math.round(12 * dlg.uiScale))
        color: dlg.editorColors.panel
        border.width: 2
        border.color: dlg.editorColors.accent
    }

    contentItem: Item {
        id: dlgContentHost
        readonly property var studioThemeScope: dlg.studioThemeScope
        clip: true

        ColumnLayout {
            x: 0
            y: 0
            width: Math.max(1, dlgContentHost.width / dlg.uiScale)
            height: Math.max(1, dlgContentHost.height / dlg.uiScale)
            scale: dlg.uiScale
            transformOrigin: Item.TopLeft
            spacing: 0

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 20
                spacing: 14

                // Header + mode Copy / Move toggle (draggable)
                Item {
                    Layout.fillWidth: true
                    implicitHeight: transferHeaderRow.implicitHeight
                    StudioDialogDragHandle {
                        anchors.fill: parent
                        dialog: dlg
                    }
                    RowLayout {
                        id: transferHeaderRow
                        anchors.fill: parent
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: dlg.tr("studio.transfer.title", null, "Transférer des éléments entre profils")
                            color: dlg.editorColors.text
                            font.pixelSize: 20
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        RowLayout {
                            spacing: 6
                            StudioButton {
                                objectName: "transferModeCopyButton"
                                text: dlg.tr("studio.transfer.copy", null, "Copier")
                                highlighted: dlg.mode === "copy"
                                onClicked: dlg.mode = "copy"
                            }
                            StudioButton {
                                objectName: "transferModeMoveButton"
                                text: dlg.tr("studio.transfer.move", null, "Déplacer")
                                highlighted: dlg.mode === "move"
                                onClicked: dlg.mode = "move"
                            }
                        }
                    }
                }

                // Source -> Destination selectors
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: routeRow.implicitHeight + 22
                    radius: 10
                    color: dlg.editorColors.bg
                    border.width: 1
                    border.color: dlg.editorColors.border

                    RowLayout {
                        id: routeRow
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: dlg.tr("studio.transfer.sourceProfile", null, "PROFIL SOURCE")
                                color: dlg.editorColors.accentText
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 0.5
                                textFormat: Text.PlainText
                            }
                            StudioComboBox {
                                id: srcCombo
                                objectName: "transferSourceCombo"
                                Layout.fillWidth: true
                                popupZoom: dlg.uiScale
                                model: dlg.profilesList
                                textRole: "name"
                                valueRole: "id"
                                currentIndex: {
                                    for (let i = 0; i < dlg.profilesList.length; ++i)
                                        if (dlg.profilesList[i].id === dlg.sourceId) return i
                                    return 0
                                }
                                onActivated: idx => {
                                    if (idx >= 0 && idx < dlg.profilesList.length) {
                                        dlg.sourceId = dlg.profilesList[idx].id
                                        dlg._clearSelections()
                                        dlg._ensureDistinctTarget()
                                        dlg._requestInventories()
                                    }
                                }
                            }
                        }

                        StudioButton {
                            objectName: "transferSwapButton"
                            Layout.alignment: Qt.AlignBottom
                            text: "⇄"
                            enabled: dlg.profilesList.length >= 2
                            onClicked: dlg.swapProfiles()
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: dlg.tr("studio.transfer.targetProfile", null, "PROFIL DESTINATION")
                                color: dlg.editorColors.accentText
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 0.5
                                textFormat: Text.PlainText
                            }
                            StudioComboBox {
                                id: dstCombo
                                objectName: "transferTargetCombo"
                                Layout.fillWidth: true
                                popupZoom: dlg.uiScale
                                model: dlg.targetProfilesList
                                textRole: "name"
                                valueRole: "id"
                                enabled: dlg.targetProfilesList.length > 0
                                currentIndex: {
                                    for (let i = 0; i < dlg.targetProfilesList.length; ++i)
                                        if (dlg.targetProfilesList[i].id === dlg.targetId) return i
                                    return 0
                                }
                                onActivated: idx => {
                                    if (idx >= 0 && idx < dlg.targetProfilesList.length) {
                                        dlg.targetId = dlg.targetProfilesList[idx].id
                                        dlg.targetPageId = ""
                                        if (dlg.profileManager) dlg.profileManager.inspectProfile(dlg.targetId)
                                    }
                                }
                            }
                        }
                    }
                }

                // Section tabs with selection counters
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [
                            { key: "pages", label: dlg.tr("studio.transfer.tabPages", null, "Pages"), count: dlg.selectedPages.length },
                            { key: "widgets", label: dlg.tr("studio.transfer.tabWidgets", null, "Widgets"), count: dlg.selectedWidgets.length },
                            { key: "accounts", label: dlg.tr("studio.transfer.tabAccounts", null, "Comptes"), count: dlg.selectedTwitch.length + (dlg.includeObs ? 1 : 0) },
                            { key: "playlists", label: dlg.tr("studio.transfer.tabPlaylists", null, "Playlists"), count: dlg.selectedPlaylists.length },
                            { key: "settings", label: dlg.tr("studio.transfer.tabSettings", null, "Réglages"), count: dlg.copySettings ? 1 : 0 }
                        ]
                        delegate: Button {
                            id: secBtn
                            required property var modelData
                            readonly property bool chosen: dlg.activeSection === modelData.key
                            objectName: "transferTab_" + modelData.key
                            Layout.fillWidth: true
                            implicitHeight: 34
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: dlg.activeSection = modelData.key
                            background: Rectangle {
                                radius: 7
                                color: secBtn.chosen ? dlg.editorColors.accent
                                    : secBtn.hovered ? dlg.editorColors.hover : dlg.editorColors.surface
                                border.width: secBtn.chosen ? 0 : 1
                                border.color: dlg.editorColors.border
                            }
                            contentItem: Text {
                                text: secBtn.modelData.label + (secBtn.modelData.count > 0 ? " (" + secBtn.modelData.count + ")" : "")
                                color: secBtn.chosen ? dlg.editorColors.onAccent : dlg.editorColors.text
                                font.pixelSize: 13
                                font.bold: secBtn.chosen || secBtn.modelData.count > 0
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }

                // Main section body
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: dlg.editorColors.bg
                    border.width: 1
                    border.color: dlg.editorColors.border

                    // Empty state when fewer than 2 profiles exist
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        visible: dlg.profilesList.length < 2
                        text: dlg.tr("studio.transfer.needTwoProfiles", null, "Crée au moins un second profil pour pouvoir copier ou déplacer des éléments entre profils.")
                        color: dlg.editorColors.text
                        opacity: 0.78
                        font.pixelSize: 14
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        visible: dlg.profilesList.length >= 2

                        // Extra bar for Widgets tab: filter by source page + choose destination page
                        RowLayout {
                            Layout.fillWidth: true
                            visible: dlg.activeSection === "widgets"
                            spacing: 8

                            Text { text: dlg.tr("studio.transfer.sourcePage", null, "Page source :"); color: dlg.editorColors.text; font.pixelSize: 13; font.bold: true }
                            StudioComboBox {
                                Layout.fillWidth: true
                                popupZoom: dlg.uiScale
                                model: {
                                    const base = [{ pid: "", name: dlg.tr("studio.transfer.allPages", null, "Toutes les pages") }]
                                    const sp = dlg.sourceInventory && Array.isArray(dlg.sourceInventory.pages) ? dlg.sourceInventory.pages : []
                                    return base.concat(sp)
                                }
                                textRole: "name"
                                valueRole: "pid"
                                currentIndex: {
                                    const sp = dlg.sourceInventory && Array.isArray(dlg.sourceInventory.pages) ? dlg.sourceInventory.pages : []
                                    for (let i = 0; i < sp.length; ++i)
                                        if (sp[i].pid === dlg.widgetSourcePageFilter) return i + 1
                                    return 0
                                }
                                onActivated: idx => {
                                    const sp = dlg.sourceInventory && Array.isArray(dlg.sourceInventory.pages) ? dlg.sourceInventory.pages : []
                                    dlg.widgetSourcePageFilter = idx > 0 && idx - 1 < sp.length ? sp[idx - 1].pid : ""
                                }
                            }

                            Text { text: dlg.tr("studio.transfer.targetPage", null, "Vers page cible :"); color: dlg.editorColors.text; font.pixelSize: 13; font.bold: true }
                            StudioComboBox {
                                objectName: "transferTargetPageCombo"
                                Layout.fillWidth: true
                                popupZoom: dlg.uiScale
                                model: dlg.targetInventory && Array.isArray(dlg.targetInventory.pages) ? dlg.targetInventory.pages : []
                                textRole: "name"
                                valueRole: "pid"
                                currentIndex: {
                                    const tp = dlg.targetInventory && Array.isArray(dlg.targetInventory.pages) ? dlg.targetInventory.pages : []
                                    for (let i = 0; i < tp.length; ++i)
                                        if (tp[i].pid === dlg.targetPageId) return i
                                    return 0
                                }
                                onActivated: idx => {
                                    const tp = dlg.targetInventory && Array.isArray(dlg.targetInventory.pages) ? dlg.targetInventory.pages : []
                                    if (idx >= 0 && idx < tp.length) dlg.targetPageId = tp[idx].pid
                                }
                            }
                        }

                        // Warning when trying to move all pages out of source
                        Text {
                            Layout.fillWidth: true
                            visible: dlg.activeSection === "pages" && dlg.moveLeavesNoPages
                            text: dlg.tr("studio.transfer.moveAllPagesWarning", null, "Attention : le profil source doit conserver au moins une page. La dernière page sélectionnée restera dans la source.")
                            color: dlg.editorColors.danger
                            font.pixelSize: 13
                            font.bold: true
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText
                        }

                        ScrollView {
                            id: itemsScroll
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            contentWidth: availableWidth
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                            ScrollBar.vertical: ScrollBar {
                                id: itemsBar
                                readonly property bool canScroll: size > 0 && size < 0.999
                                property bool scrollingRecent: false
                                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                                parent: itemsScroll
                                x: itemsScroll.width - width
                                y: itemsScroll.topPadding
                                height: itemsScroll.availableHeight
                                z: 5
                                visible: canScroll
                                padding: 0
                                policy: ScrollBar.AsNeeded
                                width: 5
                                minimumSize: 0.14
                                Timer {
                                    id: itemsHideTimer
                                    interval: 450
                                    repeat: false
                                    onTriggered: itemsBar.scrollingRecent = false
                                }
                                onPositionChanged: {
                                    if (canScroll) {
                                        scrollingRecent = true
                                        itemsHideTimer.restart()
                                    }
                                }
                                contentItem: Rectangle {
                                    implicitWidth: 5
                                    implicitHeight: 24
                                    radius: 2
                                    color: itemsBar.pressed ? dlg.editorColors.accent : dlg.editorColors.muted
                                    opacity: !itemsBar.shown ? 0.0 : itemsBar.pressed ? 0.68 : itemsBar.hovered ? 0.50 : 0.30
                                    Behavior on opacity { NumberAnimation { duration: itemsBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                                }
                                background: Item {}
                            }

                            ColumnLayout {
                                width: Math.max(0, itemsScroll.availableWidth - (itemsBar.canScroll ? 10 : 0))
                                spacing: 8

                                // TAB: PAGES
                                Repeater {
                                    model: dlg.activeSection === "pages" && dlg.sourceInventory ? (dlg.sourceInventory.pages || []) : []
                                    delegate: TransferRow {
                                        required property var modelData
                                        objectName: "transferPageRow_" + modelData.pid
                                        checked: dlg.selectedPages.indexOf(modelData.pid) >= 0
                                        title: modelData.name
                                        subtitle: dlg.trn("studio.pages.widgetCount", modelData.widgetCount || 0, null, "{count} widget", "{count} widgets")
                                            + (modelData.icon ? dlg.tr("studio.transfer.iconMeta", { icon: modelData.icon }, " · icône : " + modelData.icon) : "")
                                        badge: dlg.mode === "move" ? dlg.tr("studio.transfer.move", null, "Déplacer") : dlg.tr("studio.transfer.copy", null, "Copier")
                                        onToggled: dlg.selectedPages = dlg._toggleInArray(dlg.selectedPages, modelData.pid)
                                    }
                                }

                                // TAB: WIDGETS
                                Repeater {
                                    model: dlg.activeSection === "widgets" ? dlg.filteredSourceWidgets : []
                                    delegate: TransferRow {
                                        required property var modelData
                                        objectName: "transferWidgetRow_" + modelData.wid
                                        checked: dlg.selectedWidgets.indexOf(modelData.wid) >= 0
                                        title: (modelData.label && modelData.label.length > 0 ? modelData.label : modelData.kind)
                                        subtitle: dlg.tr("studio.transfer.widgetSubtitle", { page: modelData.pageName, kind: modelData.kind, w: modelData.gw, h: modelData.gh }, "Page « " + modelData.pageName + " » · " + modelData.kind + " (" + modelData.gw + "×" + modelData.gh + ")")
                                        badge: modelData.single ? dlg.tr("studio.transfer.uniqueBadge", null, "Unique") : ""
                                        onToggled: dlg.selectedWidgets = dlg._toggleInArray(dlg.selectedWidgets, modelData.wid)
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: dlg.activeSection === "widgets" && dlg.filteredSourceWidgets.length === 0
                                    text: dlg.tr("studio.transfer.noWidgets", null, "Aucun widget dans cette sélection.")
                                    color: dlg.editorColors.muted
                                    font.pixelSize: 13
                                }

                                // TAB: ACCOUNTS (Twitch + OBS)
                                Repeater {
                                    model: dlg.activeSection === "accounts" && dlg.sourceInventory ? (dlg.sourceInventory.twitchAccounts || []) : []
                                    delegate: TransferRow {
                                        required property var modelData
                                        objectName: "transferTwitchRow_" + modelData.user_id
                                        checked: dlg.selectedTwitch.indexOf(modelData.user_id) >= 0
                                        title: "Twitch · " + modelData.login
                                        subtitle: modelData.hasFavorites
                                            ? dlg.tr("studio.transfer.twitchWithFavorites", { count: modelData.favoriteCount }, "Inclut " + modelData.favoriteCount + " favori(s) affilié(s) · permissions privées 600")
                                            : dlg.tr("studio.transfer.twitchNoFavorites", null, "Compte Twitch · permissions privées 600")
                                        badge: "Twitch"
                                        onToggled: dlg.selectedTwitch = dlg._toggleInArray(dlg.selectedTwitch, modelData.user_id)
                                    }
                                }
                                TransferRow {
                                    objectName: "transferObsRow"
                                    visible: dlg.activeSection === "accounts" && !!(dlg.sourceInventory && dlg.sourceInventory.obs && dlg.sourceInventory.obs.configured)
                                    checked: dlg.includeObs
                                    title: "OBS WebSocket"
                                    subtitle: dlg.sourceInventory && dlg.sourceInventory.obs
                                        ? dlg.tr("studio.transfer.obsSubtitle", { host: dlg.sourceInventory.obs.host, port: dlg.sourceInventory.obs.port }, dlg.sourceInventory.obs.host + ":" + dlg.sourceInventory.obs.port + " · mot de passe conservé en chmod 600")
                                        : ""
                                    badge: "OBS"
                                    onToggled: dlg.includeObs = !dlg.includeObs
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: dlg.activeSection === "accounts"
                                        && (!dlg.sourceInventory
                                            || ((dlg.sourceInventory.twitchAccounts || []).length === 0
                                                && !(dlg.sourceInventory.obs && dlg.sourceInventory.obs.configured)))
                                    text: dlg.tr("studio.transfer.noAccounts", null, "Aucun compte Twitch ou OBS configuré dans le profil source.")
                                    color: dlg.editorColors.muted
                                    font.pixelSize: 13
                                }

                                // TAB: PLAYLISTS
                                Repeater {
                                    model: dlg.activeSection === "playlists" && dlg.sourceInventory ? (dlg.sourceInventory.playlists || []) : []
                                    delegate: TransferRow {
                                        required property var modelData
                                        objectName: "transferPlaylistRow_" + modelData.filename
                                        checked: dlg.selectedPlaylists.indexOf(modelData.filename) >= 0
                                        title: modelData.name
                                        subtitle: dlg.tr("studio.transfer.tracksCount", { filename: modelData.filename, count: modelData.trackCount || 0 }, modelData.filename + " · " + (modelData.trackCount || 0) + " piste(s)")
                                        badge: "Playlist"
                                        onToggled: dlg.selectedPlaylists = dlg._toggleInArray(dlg.selectedPlaylists, modelData.filename)
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: dlg.activeSection === "playlists" && (!dlg.sourceInventory || (dlg.sourceInventory.playlists || []).length === 0)
                                    text: dlg.tr("studio.transfer.noPlaylists", null, "Aucune playlist musicale gérée dans le profil source.")
                                    color: dlg.editorColors.muted
                                    font.pixelSize: 13
                                }

                                // TAB: SETTINGS (copy only)
                                TransferRow {
                                    objectName: "transferSettingsRow"
                                    visible: dlg.activeSection === "settings"
                                    checked: dlg.copySettings
                                    title: dlg.tr("studio.transfer.settingsTitle", null, "Apparence et réglages globaux")
                                    subtitle: dlg.tr("studio.transfer.settingsSubtitle", null, "Copie le thème du dashboard, le design boutons/widgets/icônes/audio, le tiroir et le thème d’icônes de pages (toujours en copie, jamais retiré de la source).")
                                    badge: dlg.tr("studio.transfer.copyOnlyBadge", null, "Copie seule")
                                    onToggled: dlg.copySettings = !dlg.copySettings
                                }
                            }
                        }
                    }
                }

                // Result / warnings banner
                Rectangle {
                    Layout.fillWidth: true
                    visible: dlg.feedbackText.length > 0
                    implicitHeight: fbCol.implicitHeight + 16
                    radius: 8
                    color: dlg.editorColors.surface
                    border.width: 1
                    border.color: dlg.feedbackError ? dlg.editorColors.danger : dlg.editorColors.accent
                    ColumnLayout {
                        id: fbCol
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: dlg.feedbackText
                            color: dlg.feedbackError ? dlg.editorColors.danger : dlg.editorColors.accentText
                            font.pixelSize: 13
                            font.bold: true
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText
                        }
                        Repeater {
                            model: dlg.feedbackWarnings
                            delegate: Text {
                                required property string modelData
                                Layout.fillWidth: true
                                text: "• " + modelData
                                color: dlg.editorColors.text
                                opacity: 0.80
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: dlg.editorColors.border
                    opacity: 0.65
                }

                // Footer actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        text: dlg.totalSelectedCount > 0
                            ? (dlg.tr("studio.transfer.selectedSummary", { count: dlg.totalSelectedCount }, dlg.totalSelectedCount + " élément(s) sélectionné(s)") + (dlg.mode === "move" ? dlg.tr("studio.transfer.moveRemovedSuffix", null, " · retirés de la source après transfert") : ""))
                            : dlg.tr("studio.transfer.selectPrompt", null, "Sélectionne un ou plusieurs éléments dans les onglets ci-dessus.")
                        color: dlg.editorColors.text
                        opacity: 0.80
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    StudioButton {
                        objectName: "transferCloseButton"
                        text: dlg.tr("studio.profiles.close", null, "Fermer")
                        onClicked: dlg.close()
                    }
                    StudioButton {
                        objectName: "transferExecuteButton"
                        primary: true
                        text: dlg.mode === "move"
                            ? dlg.tr("studio.transfer.moveToTarget", { name: dlg.targetName || "…" }, "Déplacer vers « " + (dlg.targetName || "…") + " »")
                            : dlg.tr("studio.transfer.copyToTarget", { name: dlg.targetName || "…" }, "Copier vers « " + (dlg.targetName || "…") + " »")
                        enabled: !!dlg.profileManager && !dlg.profileManager.busy && dlg.profilesList.length >= 2 && dlg.targetId.length > 0 && dlg.totalSelectedCount > 0
                        onClicked: dlg.executeTransfer()
                    }
                }
            }
        }
    }
}
