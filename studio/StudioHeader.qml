import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette

Rectangle {
    id: studioHeader
    required property var win
    required property var colors
    readonly property alias currentIndex: studioTabs.currentIndex
    property var contributions: []
    readonly property string currentId: studioTabs.currentItem ? studioTabs.currentItem.tabId : "pages"
    function selectTabById(targetId) {
        for (let i = 0; i < studioTabs.count; ++i) {
            const item = studioTabs.itemAt(i)
            if (item && item.tabId === targetId) {
                studioTabs.currentIndex = i
                return true
            }
        }
        return false
    }
    readonly property var profileManager: win && win.service && win.service.profiles ? win.service.profiles : null
    readonly property var i18n: win && win.i18n ? win.i18n : (win && win.service && win.service.i18n ? win.service.i18n : null)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property string activeProfileName: {
        if (profileManager) {
            profileManager.revision
            if (profileManager.activeProfileName) return profileManager.activeProfileName
        }
        return studioHeader.tr("studio.header.profileDefaultName", null, "Principal")
    }
    readonly property string activeProfileIcon: {
        if (profileManager) {
            profileManager.revision
            return profileManager.activeProfileIcon || ""
        }
        return ""
    }
    readonly property string activeProfileAvatarPath: {
        if (profileManager) {
            profileManager.revision
            return profileManager.activeProfileAvatarPath || ""
        }
        return ""
    }
    readonly property string activeProfileAvatarVersion: {
        if (profileManager) {
            profileManager.revision
            return profileManager.activeProfileAvatarVersion || ""
        }
        return ""
    }
    readonly property var profilesList: {
        if (profileManager) {
            profileManager.revision
            return profileManager.profiles || []
        }
        return []
    }
    readonly property bool compactProfileSelector: studioHeader.width < 1050 || win.uiScale > 1.5
    readonly property bool lightChrome: StudioPalette.luminance(colors.bg) > 0.45
    readonly property string saveState: (win && win.store)
        ? (!win.store.ready ? "suspended" : String(win.store.saveState || "saved"))
        : "saved"
    readonly property color savedGreenText: lightChrome ? "#15803d" : "#4ade80"
    readonly property color savedGreenBorder: lightChrome ? "#22c55e" : "#24573b"
    readonly property color savedGreenFill: lightChrome ? "#dcfce7" : "#12261c"
    readonly property var deckDisplays: {
        if (!win || !win.service || typeof win.service.activeDeckDisplayList !== "function") return []
        if (win.service.profiles) win.service.profiles.revision
        if (win.service.streamDeckRuntime) { win.service.streamDeckRuntime.configRevision; win.service.streamDeckRuntime.physicalDevices }
        if (win.store) win.store.configPath
        const list = win.service.activeDeckDisplayList()
        return Array.isArray(list) ? list : []
    }
    readonly property string editedDeckDisplay: {
        if (!win || !win.service || typeof win.service.editingDisplay !== "function") return ""
        if (win.service.profiles) win.service.profiles.revision
        if (win.service.streamDeckRuntime) { win.service.streamDeckRuntime.configRevision; win.service.streamDeckRuntime.physicalDevices }
        if (win.store) win.store.configPath
        return String(win.service.editingDisplay() || "")
    }
    signal pagesClicked()

    component StudioTab: T.TabButton {
        id: tab
        required property string tabId
        objectName: "studioTab_" + tabId
        required property var header
        readonly property var win: header.win
        readonly property var colors: header.colors
        hoverEnabled: true
        font.pixelSize: Math.min(Math.round(Tokens.studioHeadingFont * win.uiScale), Math.max(11, Math.floor((tab.width - 16) / (tab.text.length * 0.56))))
        font.bold: checked
        // Do not let the platform style inset the visible tab background.
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        padding: 0
        leftPadding: 8
        rightPadding: 8
        topPadding: 0
        bottomPadding: Math.max(1, Math.round(3 * win.uiScale))
        contentItem: Text {
            textFormat: Text.PlainText
            text: tab.text
            font: tab.font
            color: tab.checked ? colors.accentText : tab.hovered ? colors.text : colors.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            // Explicit geometry: no style-dependent background size or inset.
            anchors.fill: tab
            color: tab.checked ? colors.selected : tab.hovered ? colors.hover : "transparent"
            topLeftRadius: Math.max(Tokens.studioTabMinRadius, Math.round(Tokens.studioTabRadius * win.uiScale))
            topRightRadius: topLeftRadius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            antialiasing: true
            border.width: tab.visualFocus ? 2 : 0
            border.color: tab.visualFocus ? colors.focus : colors.border
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(1, Math.round(3 * win.uiScale))
                color: colors.accent
                visible: tab.checked
            }
        }
    }
    anchors { top: parent.top; left: parent.left; right: parent.right }
    height: Math.max(Math.round(40 * win.uiScale), headerActions.implicitHeight + 4) + 2
    color: colors.panel
    Rectangle {
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 1
        color: colors.border
    }
    // Profile selector (H2): replaces the static brand on the left of the tabs; compact icon-only under 1050 px.
    Button {
        id: profileSelector
        objectName: "studioProfileSelector"
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 10 }
        height: Math.max(30, Math.round(32 * win.uiScale))
        implicitWidth: studioHeader.compactProfileSelector
            ? Math.max(46, Math.round(50 * win.uiScale))
            : Math.min(Math.round(250 * win.uiScale), Math.max(Math.round(140 * win.uiScale), Math.round(profileLabelText.implicitWidth + Math.round(64 * win.uiScale))))
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: studioHeader.tr("studio.header.activeProfileAccessible", { name: studioHeader.activeProfileName }, "Profil actif : " + studioHeader.activeProfileName)
        onClicked: {
            if (profileMenu.opened) {
                profileMenu.close()
            } else {
                if (studioHeader.profileManager && studioHeader.profileManager.refresh)
                    studioHeader.profileManager.refresh()
                profileMenu.open()
            }
        }

        background: Rectangle {
            radius: Math.max(6, Math.round(8 * win.uiScale))
            color: profileMenu.opened ? colors.selected
                : profileSelector.down ? colors.pressed
                : profileSelector.hovered ? colors.hover : colors.surface
            border.width: (profileMenu.opened || profileSelector.hovered) ? 2 : 1
            border.color: (profileMenu.opened || profileSelector.hovered) ? colors.accent : colors.border
        }

        contentItem: RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(9 * win.uiScale)
            anchors.rightMargin: Math.round(9 * win.uiScale)
            spacing: Math.round(8 * win.uiScale)

            StudioProfileAvatar {
                Layout.preferredWidth: Math.max(22, Math.round(24 * win.uiScale))
                Layout.preferredHeight: Math.max(22, Math.round(24 * win.uiScale))
                cornerRadius: Math.max(5, Math.round(6 * win.uiScale))
                colors: studioHeader.colors
                iconId: studioHeader.activeProfileIcon
                avatarPath: studioHeader.activeProfileAvatarPath
                avatarVersion: studioHeader.activeProfileAvatarVersion
            }

            Text {
                id: profileLabelText
                visible: !studioHeader.compactProfileSelector
                Layout.fillWidth: true
                text: studioHeader.activeProfileName
                color: profileMenu.opened ? colors.accentText : colors.text
                font.bold: true
                font.pixelSize: Math.max(13, Math.round(14 * win.uiScale))
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Text {
                text: profileMenu.opened ? "▴" : "▾"
                color: profileMenu.opened || profileSelector.hovered ? colors.accentText : colors.text
                font.pixelSize: Math.max(12, Math.round(14 * win.uiScale))
                font.bold: true
            }
        }

        ToolTip {
            id: profileSelectorTip
            visible: profileSelector.hovered && !profileMenu.opened
            delay: 250
            y: profileSelector.height + 6
            padding: 0
            text: studioHeader.tr("studio.header.activeProfileAccessible", { name: studioHeader.activeProfileName }, "Profil actif : " + studioHeader.activeProfileName)
            background: Rectangle {
                color: colors.surface
                border.width: 2
                border.color: colors.accent
                radius: Math.max(6, Math.round(6 * win.uiScale))
            }
            contentItem: Text {
                leftPadding: Math.round(10 * win.uiScale); rightPadding: Math.round(10 * win.uiScale)
                topPadding: Math.round(6 * win.uiScale); bottomPadding: Math.round(6 * win.uiScale)
                text: profileSelectorTip.text
                color: colors.text
                font.pixelSize: Math.max(12, Math.round(13 * win.uiScale))
                font.bold: true
                textFormat: Text.PlainText
            }
        }

        Popup {
            id: profileMenu
            objectName: "studioProfileMenu"
            readonly property real menuScale: Math.max(0.75, Math.min(2.0, Number.isFinite(win.uiScale) ? win.uiScale : 1))
            x: 0
            y: profileSelector.height + Math.round(6 * menuScale)
            width: Math.min(Math.round(340 * menuScale), Math.max(240, studioHeader.width - 20))
            padding: Math.round(12 * menuScale)
            focus: true
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

            background: Rectangle {
                radius: Math.max(8, Math.round(10 * profileMenu.menuScale))
                color: colors.panel
                border.width: 2
                border.color: colors.accent
            }

            contentItem: ColumnLayout {
                spacing: Math.round(7 * profileMenu.menuScale)

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: Math.round(6 * profileMenu.menuScale)
                    Layout.bottomMargin: Math.round(2 * profileMenu.menuScale)
                    text: studioHeader.tr("studio.header.profilesHeading", null, "PROFILS DE CONFIGURATION")
                    color: colors.accentText
                    font.pixelSize: Math.max(11, Math.round(12 * profileMenu.menuScale))
                    font.bold: true
                    font.letterSpacing: 0.7
                    textFormat: Text.PlainText
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: colors.border
                    opacity: 0.75
                }

                // Scrollable profile list (direct one-click hot switch - B1)
                ScrollView {
                    id: profileMenuScroll
                    Layout.fillWidth: true
                    Layout.maximumHeight: Math.min(Math.round(280 * profileMenu.menuScale), Math.max(140, (win ? win.height : 700) - Math.round(280 * profileMenu.menuScale)))
                    Layout.preferredHeight: Math.min(Layout.maximumHeight, profileMenuCol.implicitHeight)
                    clip: true
                    contentWidth: availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    ColumnLayout {
                        id: profileMenuCol
                        width: profileMenuScroll.availableWidth
                        spacing: Math.round(5 * profileMenu.menuScale)

                        Repeater {
                            model: studioHeader.profilesList
                            delegate: Button {
                                id: profRowBtn
                                required property var modelData
                                readonly property bool isCurrent: !!modelData.active
                                objectName: "profileMenuItem_" + modelData.id
                                Layout.fillWidth: true
                                implicitHeight: Math.round(54 * profileMenu.menuScale)
                                padding: 0
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                enabled: !studioHeader.profileManager || !studioHeader.profileManager.busy
                                onClicked: {
                                    profileMenu.close()
                                    if (!profRowBtn.isCurrent && studioHeader.profileManager)
                                        studioHeader.profileManager.switchProfile(profRowBtn.modelData.id)
                                }

                                background: Rectangle {
                                    radius: Math.max(6, Math.round(8 * profileMenu.menuScale))
                                    color: profRowBtn.isCurrent ? colors.selected
                                        : profRowBtn.down ? colors.pressed
                                        : profRowBtn.hovered ? colors.hover : colors.bg
                                    border.width: profRowBtn.isCurrent ? 2 : 1
                                    border.color: profRowBtn.isCurrent ? colors.accent
                                        : profRowBtn.hovered ? colors.border : "transparent"
                                }

                                contentItem: RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(10 * profileMenu.menuScale)
                                    anchors.rightMargin: Math.round(12 * profileMenu.menuScale)
                                    spacing: Math.round(10 * profileMenu.menuScale)
                                    StudioProfileAvatar {
                                        Layout.preferredWidth: Math.round(34 * profileMenu.menuScale)
                                        Layout.preferredHeight: Math.round(34 * profileMenu.menuScale)
                                        cornerRadius: Math.max(7, Math.round(9 * profileMenu.menuScale))
                                        colors: studioHeader.colors
                                        iconId: profRowBtn.modelData.icon || ""
                                        avatarPath: profRowBtn.modelData.avatarPath || ""
                                        avatarVersion: profRowBtn.modelData.avatarVersion || ""
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(2 * profileMenu.menuScale)
                                        Text {
                                            Layout.fillWidth: true
                                            text: profRowBtn.modelData.name
                                            color: profRowBtn.isCurrent ? colors.accentText : colors.text
                                            font.pixelSize: Math.max(13, Math.round(15 * profileMenu.menuScale))
                                            font.bold: true
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (profRowBtn.isCurrent && win && win.store) {
                                                    win.store.revision
                                                    const pCount = win.store.pages ? win.store.pages.count : (profRowBtn.modelData.pageCount || 0)
                                                    const tCount = win.service && win.service.twitchAccount ? win.service.twitchAccount.accountCount : (profRowBtn.modelData.twitchAccountCount || 0)
                                                    const obsOn = win.service && win.service.obsAccount && win.service.obsAccount.info ? !!win.service.obsAccount.info.configured : !!profRowBtn.modelData.obsConfigured
                                                    return studioHeader.tr("studio.header.pagesShort", { count: pCount }, pCount + " p.")
                                                        + (tCount > 0 ? " · Twitch (" + tCount + ")" : "")
                                                        + (obsOn ? " · OBS" : "")
                                                }
                                                const pCount = profRowBtn.modelData.pageCount || 0
                                                return studioHeader.tr("studio.header.pagesShort", { count: pCount }, pCount + " p.")
                                                    + (profRowBtn.modelData.twitchAccountCount > 0 ? " · Twitch (" + profRowBtn.modelData.twitchAccountCount + ")" : "")
                                                    + (profRowBtn.modelData.obsConfigured ? " · OBS" : "")
                                            }
                                            color: profRowBtn.isCurrent ? colors.accentText : colors.text
                                            opacity: profRowBtn.isCurrent ? 0.92 : 0.74
                                            font.pixelSize: Math.max(11, Math.round(13 * profileMenu.menuScale))
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                        }
                                    }
                                    Text {
                                        visible: profRowBtn.isCurrent
                                        text: "✓"
                                        color: colors.accentText
                                        font.pixelSize: Math.max(14, Math.round(16 * profileMenu.menuScale))
                                        font.bold: true
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: Math.round(2 * profileMenu.menuScale)
                    Layout.bottomMargin: Math.round(2 * profileMenu.menuScale)
                    height: 1
                    color: colors.border
                    opacity: 0.75
                }

                // Quick actions
                component ProfileMenuAction: Button {
                    id: actBtn
                    Layout.fillWidth: true
                    implicitHeight: Math.round(40 * profileMenu.menuScale)
                    leftPadding: Math.round(12 * profileMenu.menuScale)
                    rightPadding: Math.round(12 * profileMenu.menuScale)
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    background: Rectangle {
                        radius: Math.max(6, Math.round(7 * profileMenu.menuScale))
                        color: actBtn.down ? colors.pressed : actBtn.hovered ? colors.hover : "transparent"
                        border.width: actBtn.hovered ? 1 : 0
                        border.color: colors.border
                    }
                    contentItem: Text {
                        text: actBtn.text
                        color: actBtn.hovered ? colors.accentText : colors.text
                        font.pixelSize: Math.max(12, Math.round(14 * profileMenu.menuScale))
                        font.bold: actBtn.hovered
                        verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }
                }

                ProfileMenuAction {
                    objectName: "profileMenuCreateAction"
                    text: studioHeader.tr("studio.header.profileCreate", null, "+ Nouveau profil…")
                    onClicked: {
                        profileMenu.close()
                        if (win && win.openProfileCreate) win.openProfileCreate()
                    }
                }
                ProfileMenuAction {
                    objectName: "profileMenuCloneAction"
                    text: studioHeader.tr("studio.header.profileClone", null, "Cloner le profil actif…")
                    onClicked: {
                        profileMenu.close()
                        if (win && win.openProfileClone) win.openProfileClone()
                    }
                }
                ProfileMenuAction {
                    objectName: "profileMenuTransferAction"
                    text: studioHeader.tr("studio.header.profileTransfer", null, "Transférer des éléments…")
                    enabled: studioHeader.profilesList.length >= 2
                    opacity: enabled ? 1.0 : 0.45
                    onClicked: {
                        profileMenu.close()
                        if (win && win.openProfileTransfer) win.openProfileTransfer({})
                    }
                }
                ProfileMenuAction {
                    objectName: "profileMenuManageAction"
                    text: studioHeader.tr("studio.header.profileManage", null, "Gérer les profils…")
                    onClicked: {
                        profileMenu.close()
                        if (win && win.openProfileManage) win.openProfileManage()
                    }
                }
            }
        }
    }
    // Fixed client-area gap, independent of the content zoom.
    T.TabBar {
        id: studioTabs
        anchors { top: parent.top; bottom: parent.bottom; left: profileSelector.right; topMargin: 2; bottomMargin: 1; leftMargin: 4 }
        width: Math.max(0, Math.min(Math.round(680 * win.uiScale + extraSpace), headerActions.x - x - 12))
        position: T.TabBar.Header
        currentIndex: 1
        padding: 0
        contentHeight: availableHeight
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        spacing: 4
        readonly property int extraWidth: Math.round(160 * win.uiScale)
        readonly property real extraSpace: studioHeader.contributions.length * (extraWidth + spacing)
        readonly property real tabSpace: Math.max(0, width - 3 * spacing - Math.min(extraSpace, width * 0.25))
        background: Rectangle { color: "transparent" }
        // Supply the view ourselves rather than inherit a platform style.
        contentItem: ListView {
            anchors.fill: studioTabs
            model: studioTabs.contentModel
            currentIndex: studioTabs.currentIndex
            spacing: studioTabs.spacing
            orientation: ListView.Horizontal
            interactive: contentWidth > width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
        }
        StudioTab {
            header: studioHeader
            tabId: "global"
            text: studioHeader.tr("studio.tabs.global", null, "Global")
            width: Math.floor(studioTabs.tabSpace * 0.20)
            height: studioTabs.height
        }
        StudioTab {
            header: studioHeader
            tabId: "pages"
            text: studioHeader.tr("studio.tabs.pages", null, "Pages et widgets")
            onClicked: studioHeader.pagesClicked()
            width: Math.floor(studioTabs.tabSpace * 0.34)
            height: studioTabs.height
        }
        StudioTab {
            header: studioHeader
            tabId: "drawer"
            text: studioHeader.tr("studio.tabs.drawer", null, "Tiroir")
            width: Math.floor(studioTabs.tabSpace * 0.20)
            height: studioTabs.height
        }
        StudioTab {
            header: studioHeader
            tabId: "accounts"
            text: studioHeader.tr("studio.tabs.accounts", null, "Comptes")
            width: Math.max(0, studioTabs.tabSpace - Math.floor(studioTabs.tabSpace * 0.34) - 2 * Math.floor(studioTabs.tabSpace * 0.20))
            height: studioTabs.height
        }
        Repeater {
            model: studioHeader.contributions
            delegate: StudioTab {
                required property var modelData
                header: studioHeader
                tabId: modelData.id
                text: studioHeader.i18n && typeof studioHeader.i18n.tabTitle === "function"
                    ? studioHeader.i18n.tabTitle(modelData.id, modelData.title)
                    : modelData.title
                width: studioTabs.extraWidth
                height: studioTabs.height
            }
        }
    }
    RowLayout {
        id: headerActions
        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 10 }
        width: implicitWidth
        height: implicitHeight
        spacing: 8

        // Quick Deck display pill switcher when multiple Deck displays are active (compact).
        Rectangle {
            id: headerDeckSwitcher
            objectName: "headerDeckSwitcher"
            visible: studioHeader.deckDisplays.length > 1 && studioHeader.width >= 1180 && win.uiScale <= 1.35
            Layout.preferredHeight: 30
            implicitWidth: headerDeckRow.implicitWidth + 6
            radius: 8
            color: studioHeader.colors.surface
            border.width: 1
            border.color: studioHeader.colors.border

            RowLayout {
                id: headerDeckRow
                anchors.centerIn: parent
                spacing: 3
                Repeater {
                    model: studioHeader.deckDisplays.slice(0, 3)
                    delegate: Button {
                        id: hdrDeckBtn
                        required property var modelData
                        readonly property bool isActive: modelData.name === studioHeader.editedDeckDisplay
                        implicitHeight: 24
                        leftPadding: 8
                        rightPadding: 8
                        topPadding: 0
                        bottomPadding: 0
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        onClicked: {
                            if (!isActive && win && win.service && typeof win.service.editDisplayInStudio === "function")
                                win.service.editDisplayInStudio(modelData.name, modelData.canvasCols || 64, modelData.canvasRows || 18)
                        }
                        background: Rectangle {
                            radius: 6
                            color: hdrDeckBtn.isActive ? studioHeader.colors.accent
                                : hdrDeckBtn.hovered ? studioHeader.colors.hover : "transparent"
                        }
                        contentItem: Text {
                            text: hdrDeckBtn.modelData.label || hdrDeckBtn.modelData.name
                            color: hdrDeckBtn.isActive ? studioHeader.colors.onAccent : studioHeader.colors.muted
                            font.pixelSize: 11
                            font.bold: hdrDeckBtn.isActive
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }

        // Live auto-save status pill (matches the green "Sauvegardé" pill UX).
        Rectangle {
            id: headerSaveBadge
            objectName: "headerSaveBadge"
            visible: !!(win && win.store) && studioHeader.width >= 960
            Layout.preferredHeight: 30
            implicitWidth: headerSaveRow.implicitWidth + 18
            radius: 8
            readonly property bool isSaved: studioHeader.saveState === "saved"
            readonly property bool isPending: studioHeader.saveState === "pending" || studioHeader.saveState === "saving"
            readonly property bool isError: studioHeader.saveState === "error" || studioHeader.saveState === "suspended"
            color: isError ? studioHeader.colors.danger
                : isPending ? studioHeader.colors.selected
                : studioHeader.savedGreenFill
            border.width: 1
            border.color: isError ? studioHeader.colors.danger
                : isPending ? studioHeader.colors.accent
                : studioHeader.savedGreenBorder

            RowLayout {
                id: headerSaveRow
                anchors.centerIn: parent
                spacing: 6
                Image {
                    visible: headerSaveBadge.isSaved
                    Layout.preferredWidth: 13
                    Layout.preferredHeight: 13
                    source: Qt.resolvedUrl("icons/actions/check.svg")
                    sourceSize: Qt.size(26, 26)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: visible
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: studioHeader.savedGreenText
                        autoPaddingEnabled: false
                    }
                }
                Rectangle {
                    visible: !headerSaveBadge.isSaved
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 4
                    color: headerSaveBadge.isError ? studioHeader.colors.dangerText : studioHeader.colors.accent
                }
                Text {
                    text: studioHeader.saveState === "suspended"
                        ? studioHeader.tr("studio.status.saveSuspended", null, "Sauvegarde suspendue")
                        : studioHeader.saveState === "error"
                            ? studioHeader.tr("studio.status.saveError", null, "Échec d’enregistrement")
                            : studioHeader.saveState === "pending"
                                ? studioHeader.tr("studio.status.savePending", null, "À enregistrer")
                                : studioHeader.saveState === "saving"
                                    ? studioHeader.tr("studio.status.saving", null, "Enregistrement…")
                                    : studioHeader.tr("studio.header.savedPill", null, "Sauvegardé")
                    color: headerSaveBadge.isError ? studioHeader.colors.dangerText
                        : headerSaveBadge.isPending ? studioHeader.colors.accentText
                        : studioHeader.savedGreenText
                    font.pixelSize: 12
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }

        Button {
            id: hideTrayBtn
            objectName: "hideToTrayButton"
            width: 30
            height: 30
            implicitWidth: 30
            implicitHeight: 30
            padding: 0
            hoverEnabled: true
            Accessible.name: studioHeader.tr("studio.header.hideToTray", null, "Masquer dans le tray")
            onClicked: win.hideRequested()
            background: StudioControlBackground {
                owner: hideTrayBtn
                ink: studioHeader.colors
                flat: false
            }
            contentItem: Item {
                Image {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: Qt.resolvedUrl("icons/actions/minimize-tray.svg")
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: (hideTrayBtn.hovered || hideTrayBtn.down)
                            ? studioHeader.colors.accent
                            : studioHeader.colors.text
                        autoPaddingEnabled: false
                    }
                }
            }
            ToolTip {
                id: hideTrayTip
                visible: hideTrayBtn.hovered
                delay: 300
                text: studioHeader.tr("studio.header.hideToTray", null, "Masquer dans le tray")
                background: Rectangle {
                    color: studioHeader.colors.panel
                    border.width: 1
                    border.color: studioHeader.colors.border
                    radius: 5
                }
                contentItem: Text {
                    text: hideTrayTip.text
                    color: studioHeader.colors.text
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
