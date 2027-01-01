import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Layouts
import "../design"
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
    readonly property int controlHeight: Math.max(30, Math.round(34 * win.uiScale))
    readonly property int controlRadius: Math.max(6, Math.round(8 * win.uiScale))
    readonly property int controlFontSize: Math.max(12, Math.round(13 * win.uiScale))
    readonly property bool compactBrand: studioHeader.width < Math.round(1320 * win.uiScale)
    readonly property bool compactProfileSelector: studioHeader.width < 1050 || win.uiScale > 1.5
    readonly property string preferredTabStyle: (win && (win.effectiveHeaderTabStyle === "icon" || win.effectiveHeaderTabStyle === "both")) ? win.effectiveHeaderTabStyle : "label"
    readonly property bool autoIconFallback: preferredTabStyle !== "icon" && studioTabs.availW > 0 && studioTabs.naturalPreferredW > studioTabs.availW
    readonly property string effectiveTabStyle: (preferredTabStyle === "icon" || autoIconFallback) ? "icon" : preferredTabStyle
    readonly property bool iconTabsMode: effectiveTabStyle === "icon"
    function iconForTabId(id) {
        if (id === "global") return Qt.resolvedUrl("icons/pages/settings.svg")
        if (id === "pages") return Qt.resolvedUrl("icons/pages/dashboard.svg")
        if (id === "macros") return Qt.resolvedUrl("icons/pages/shortcuts.svg")
        if (id === "drawer") return Qt.resolvedUrl("icons/actions/sliders.svg")
        if (id === "accounts") return Qt.resolvedUrl("icons/actions/profile.svg")
        if (id === "devices") return Qt.resolvedUrl("icons/categories/hardware.svg")
        return Qt.resolvedUrl("icons/categories/hardware.svg")
    }
    readonly property bool lightChrome: StudioPalette.luminance(colors.bg) > 0.45
    readonly property string saveState: (win && win.store)
        ? (!win.store.ready ? "suspended" : String(win.store.saveState || "saved"))
        : "saved"
    readonly property color savedGreenText: lightChrome ? "#15803d" : "#4ade80"
    readonly property color savedGreenBorder: lightChrome ? "#22c55e" : "#24573b"
    readonly property color savedGreenFill: lightChrome ? "#dcfce7" : "#12261c"
    signal pagesClicked()

    component StudioTab: T.TabButton {
        id: tab
        required property string tabId
        objectName: "studioTab_" + tabId
        required property var header
        property url iconSource: header.iconForTabId(tabId)
        readonly property var win: header.win
        readonly property var colors: header.colors
        readonly property string effectiveStyle: header.effectiveTabStyle
        readonly property bool iconOnly: effectiveStyle === "icon"
        readonly property bool showIcon: effectiveStyle === "icon" || effectiveStyle === "both"
        readonly property bool showLabel: effectiveStyle === "label" || effectiveStyle === "both"
        readonly property int iconSize: Math.max(15, Math.round(17 * win.uiScale))
        readonly property int iconGap: Math.max(6, Math.round(7 * win.uiScale))
        readonly property int textPadX: Math.round(15 * win.uiScale)
        readonly property int textModeWidth: Math.max(Math.round(74 * win.uiScale), Math.ceil(tabMetrics.advanceWidth) + textPadX * 2)
        readonly property int bothModeWidth: Math.max(Math.round(92 * win.uiScale), iconSize + iconGap + Math.ceil(tabMetrics.advanceWidth) + textPadX * 2)
        readonly property int iconModeWidth: Math.max(header.controlHeight + Math.round(6 * win.uiScale), Math.round(40 * win.uiScale))
        readonly property int preferredModeWidth: header.preferredTabStyle === "icon" ? iconModeWidth : (header.preferredTabStyle === "both" ? bothModeWidth : textModeWidth)
        readonly property color fgColor: tab.checked ? colors.accentText : tab.hovered ? colors.text : colors.muted
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tab.text
        font.pixelSize: header.controlFontSize
        font.bold: checked
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        padding: 0
        leftPadding: iconOnly ? 0 : textPadX
        rightPadding: iconOnly ? 0 : textPadX
        topPadding: 0
        bottomPadding: 0
        implicitHeight: header.controlHeight
        implicitWidth: effectiveStyle === "icon" ? iconModeWidth : (effectiveStyle === "both" ? bothModeWidth : textModeWidth)
        width: implicitWidth
        height: header.controlHeight

        TextMetrics {
            id: tabMetrics
            font.pixelSize: header.controlFontSize
            font.bold: true
            text: tab.text
        }

        EdgeToolTip {
            palette: tab.colors
            uiScale: tab.win ? tab.win.uiScale : 1.0
            visible: tab.iconOnly && tab.hovered
            text: tab.text
        }

        contentItem: Item {
            implicitWidth: tabContentRow.implicitWidth
            implicitHeight: header.controlHeight

            Row {
                id: tabContentRow
                anchors.centerIn: parent
                spacing: (tab.showIcon && tab.showLabel) ? tab.iconGap : 0

                Item {
                    visible: tab.showIcon
                    width: tab.iconSize
                    height: tab.iconSize
                    anchors.verticalCenter: parent.verticalCenter

                    Image {
                        id: tabIconImg
                        anchors.fill: parent
                        source: tab.iconSource
                        sourceSize.width: tab.iconSize * 2
                        sourceSize.height: tab.iconSize * 2
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: tabIconImg
                        source: tabIconImg
                        colorization: 1.0
                        colorizationColor: tab.fgColor
                    }
                }

                Text {
                    id: tabLabel
                    visible: tab.showLabel
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: tab.text
                    font: tab.font
                    color: tab.fgColor
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
        background: Rectangle {
            anchors.fill: parent
            radius: header.controlRadius
            color: tab.checked ? colors.selected
                : tab.down ? colors.pressed
                : tab.hovered ? colors.hover : "transparent"
            border.width: (tab.checked || tab.visualFocus) ? 1.5 : 1
            border.color: tab.visualFocus ? colors.focus
                : tab.checked ? colors.accent
                : (tab.hovered || tab.down) ? colors.border : "transparent"
            antialiasing: true
            Behavior on color { ColorAnimation { duration: 110 } }
            Behavior on border.color { ColorAnimation { duration: 110 } }
        }
    }
    anchors { top: parent.top; left: parent.left; right: parent.right }
    height: controlHeight + Math.round(14 * win.uiScale)
    color: colors.panel
    Rectangle {
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 1
        color: colors.border
    }

    // Left cluster: application icon + brand title + profile selector
    RowLayout {
        id: leftCluster
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
        spacing: Math.round(10 * win.uiScale)

        RowLayout {
            id: brandRow
            objectName: "studioHeaderBrand"
            spacing: Math.round(7 * win.uiScale)
            Layout.alignment: Qt.AlignVCenter

            Image {
                Layout.preferredWidth: Math.max(22, Math.round(24 * win.uiScale))
                Layout.preferredHeight: Math.max(22, Math.round(24 * win.uiScale))
                source: Qt.resolvedUrl("../assets/tray.svg")
                sourceSize: Qt.size(48, 48)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Text {
                visible: !studioHeader.compactBrand
                text: "EdgeDeck Studio"
                color: colors.text
                font.pixelSize: Math.max(13, Math.round(14 * win.uiScale))
                font.bold: true
                textFormat: Text.PlainText
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: Math.round(studioHeader.controlHeight * 0.56)
            Layout.alignment: Qt.AlignVCenter
            color: colors.border
            opacity: 0.75
        }

        // Profile selector (H2): compact avatar-only under narrow widths.
        Button {
            id: profileSelector
            objectName: "studioProfileSelector"
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: studioHeader.controlHeight
            height: studioHeader.controlHeight
            implicitHeight: studioHeader.controlHeight
            implicitWidth: studioHeader.compactProfileSelector
                ? Math.max(46, Math.round(50 * win.uiScale))
                : Math.min(Math.round(210 * win.uiScale), Math.max(Math.round(124 * win.uiScale), Math.round(profileLabelText.implicitWidth + Math.round(58 * win.uiScale))))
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
                radius: studioHeader.controlRadius
                color: profileMenu.opened ? colors.selected
                    : profileSelector.down ? colors.pressed
                    : profileSelector.hovered ? colors.hover : colors.surface
                border.width: (profileMenu.opened || profileSelector.hovered) ? 1.5 : 1
                border.color: (profileMenu.opened || profileSelector.hovered) ? colors.accent : colors.border
                Behavior on color { ColorAnimation { duration: 110 } }
                Behavior on border.color { ColorAnimation { duration: 110 } }
            }

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(8 * win.uiScale)
                anchors.rightMargin: Math.round(8 * win.uiScale)
                spacing: Math.round(7 * win.uiScale)

                StudioProfileAvatar {
                    Layout.preferredWidth: Math.max(20, Math.round(22 * win.uiScale))
                    Layout.preferredHeight: Math.max(20, Math.round(22 * win.uiScale))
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
                    font.pixelSize: studioHeader.controlFontSize
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    text: profileMenu.opened ? "▴" : "▾"
                    color: profileMenu.opened || profileSelector.hovered ? colors.accentText : colors.text
                    font.pixelSize: studioHeader.controlFontSize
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
                                                    const yCount = win.service && win.service.youtubeAccount ? win.service.youtubeAccount.accountCount : (profRowBtn.modelData.youtubeAccountCount || 0)
                                                    const obsOn = win.service && win.service.obsAccount && win.service.obsAccount.info ? !!win.service.obsAccount.info.configured : !!profRowBtn.modelData.obsConfigured
                                                    return studioHeader.tr("studio.header.pagesShort", { count: pCount }, pCount + " p.")
                                                        + (tCount > 0 ? " · Twitch (" + tCount + ")" : "")
                                                        + (yCount > 0 ? " · YouTube (" + yCount + ")" : "")
                                                        + (obsOn ? " · OBS" : "")
                                                }
                                                const pCount = profRowBtn.modelData.pageCount || 0
                                                return studioHeader.tr("studio.header.pagesShort", { count: pCount }, pCount + " p.")
                                                    + (profRowBtn.modelData.twitchAccountCount > 0 ? " · Twitch (" + profRowBtn.modelData.twitchAccountCount + ")" : "")
                                                    + (profRowBtn.modelData.youtubeAccountCount > 0 ? " · YouTube (" + profRowBtn.modelData.youtubeAccountCount + ")" : "")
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
    }

    // Center navigation buttons (former tabs), horizontally centered with anti-overlap clamping.
    T.TabBar {
        id: studioTabs
        readonly property real leftBound: leftCluster.x + leftCluster.width + Math.round(12 * win.uiScale)
        readonly property real rightBound: headerActions.x - Math.round(12 * win.uiScale)
        readonly property real availW: Math.max(0, rightBound - leftBound)
        readonly property real naturalPreferredW: {
            void studioHeader.activeLocale
            void studioHeader.contributions
            void studioHeader.preferredTabStyle
            void win.uiScale
            let total = 0
            for (let i = 0; i < count; ++i) {
                const it = itemAt(i)
                if (it) total += (it.preferredModeWidth !== undefined ? it.preferredModeWidth : it.implicitWidth)
            }
            if (count > 1) total += (count - 1) * spacing
            return Math.ceil(total)
        }
        readonly property real naturalW: {
            void studioHeader.activeLocale
            void studioHeader.contributions
            void studioHeader.effectiveTabStyle
            void win.uiScale
            let total = 0
            for (let i = 0; i < count; ++i) {
                const it = itemAt(i)
                if (it) total += it.implicitWidth
            }
            if (count > 1) total += (count - 1) * spacing
            return Math.ceil(total)
        }
        readonly property real desiredW: Math.min(availW, Math.max(0, naturalW))
        x: Math.max(leftBound, Math.min(Math.max(leftBound, rightBound - desiredW), Math.round((studioHeader.width - desiredW) / 2)))
        anchors.verticalCenter: parent.verticalCenter
        width: desiredW
        height: studioHeader.controlHeight
        position: T.TabBar.Header
        currentIndex: 1
        padding: 0
        contentHeight: studioHeader.controlHeight
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        spacing: Math.round(6 * win.uiScale)
        background: Rectangle { color: "transparent" }
        // Supply the view ourselves rather than inherit a platform style.
        contentItem: ListView {
            id: tabsListView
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
        }
        StudioTab {
            header: studioHeader
            tabId: "pages"
            text: studioHeader.tr("studio.tabs.pages", null, "Pages et widgets")
            onClicked: studioHeader.pagesClicked()
        }
        StudioTab {
            header: studioHeader
            tabId: "macros"
            text: studioHeader.tr("studio.tabs.macros", null, "Macros")
        }
        StudioTab {
            header: studioHeader
            tabId: "drawer"
            text: studioHeader.tr("studio.tabs.drawer", null, "Tiroir")
        }
        StudioTab {
            header: studioHeader
            tabId: "accounts"
            text: studioHeader.tr("studio.tabs.accounts", null, "Comptes")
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
            }
        }
    }

    // Right cluster: global Studio zoom pill + save status badge + hide-to-tray button (unified height & radius)
    RowLayout {
        id: headerActions
        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 12 }
        width: implicitWidth
        height: studioHeader.controlHeight
        spacing: Math.round(8 * win.uiScale)

        // Global Studio Zoom control (− XXX % +), always accessible across all Studio tabs
        Rectangle {
            id: headerZoomPill
            objectName: "headerZoomPill"
            visible: !!(win && typeof win.changeZoom === "function")
            Layout.preferredHeight: studioHeader.controlHeight
            implicitHeight: studioHeader.controlHeight
            implicitWidth: headerZoomRow.implicitWidth + Math.round(8 * win.uiScale)
            radius: studioHeader.controlRadius
            color: studioHeader.colors.surface
            border.width: 1
            border.color: studioHeader.colors.border

            readonly property int btnSize: Math.max(22, Math.round(24 * win.uiScale))
            readonly property int btnRadius: Math.max(5, Math.round(6 * win.uiScale))

            RowLayout {
                id: headerZoomRow
                anchors.centerIn: parent
                spacing: Math.max(1, Math.round(2 * win.uiScale))

                Button {
                    id: headerZoomOutBtn
                    objectName: "headerZoomOutButton"
                    width: headerZoomPill.btnSize; height: headerZoomPill.btnSize
                    implicitWidth: headerZoomPill.btnSize; implicitHeight: headerZoomPill.btnSize
                    padding: 0
                    hoverEnabled: true; focusPolicy: Qt.NoFocus
                    enabled: !!(win && win.zoomPercent > 75)
                    Accessible.name: studioHeader.tr("studio.catalog.zoomOut", null, "Réduire le zoom")
                    onClicked: if (win && win.changeZoom) win.changeZoom(Math.max(75, win.zoomPercent - 10))
                    background: Rectangle {
                        radius: headerZoomPill.btnRadius
                        color: headerZoomOutBtn.down ? studioHeader.colors.pressed
                            : headerZoomOutBtn.hovered ? studioHeader.colors.hover : "transparent"
                    }
                    contentItem: Text {
                        text: "−"
                        font.pixelSize: Math.max(13, Math.round(14 * win.uiScale))
                        font.bold: true
                        color: headerZoomOutBtn.enabled ? studioHeader.colors.text : studioHeader.colors.disabled
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }
                }

                Button {
                    id: headerZoomResetBtn
                    objectName: "headerZoomResetButton"
                    implicitHeight: headerZoomPill.btnSize
                    leftPadding: Math.max(4, Math.round(6 * win.uiScale))
                    rightPadding: Math.max(4, Math.round(6 * win.uiScale))
                    topPadding: 0; bottomPadding: 0
                    hoverEnabled: true; focusPolicy: Qt.NoFocus
                    Accessible.name: studioHeader.tr("studio.catalog.zoomReset", null, "Réinitialiser le zoom à 100 %")
                    onClicked: if (win && win.changeZoom) win.changeZoom(100)
                    background: Rectangle {
                        radius: headerZoomPill.btnRadius
                        color: headerZoomResetBtn.down ? studioHeader.colors.pressed
                            : headerZoomResetBtn.hovered ? studioHeader.colors.hover : "transparent"
                    }
                    contentItem: Text {
                        text: (win ? win.zoomPercent : 100) + " %"
                        font.pixelSize: Math.max(11, Math.round(12 * win.uiScale))
                        font.bold: true
                        color: studioHeader.colors.text
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }
                }

                Button {
                    id: headerZoomInBtn
                    objectName: "headerZoomInButton"
                    width: headerZoomPill.btnSize; height: headerZoomPill.btnSize
                    implicitWidth: headerZoomPill.btnSize; implicitHeight: headerZoomPill.btnSize
                    padding: 0
                    hoverEnabled: true; focusPolicy: Qt.NoFocus
                    enabled: !!(win && win.zoomPercent < 200)
                    Accessible.name: studioHeader.tr("studio.catalog.zoomIn", null, "Augmenter le zoom")
                    onClicked: if (win && win.changeZoom) win.changeZoom(Math.min(200, win.zoomPercent + 10))
                    background: Rectangle {
                        radius: headerZoomPill.btnRadius
                        color: headerZoomInBtn.down ? studioHeader.colors.pressed
                            : headerZoomInBtn.hovered ? studioHeader.colors.hover : "transparent"
                    }
                    contentItem: Text {
                        text: "+"
                        font.pixelSize: Math.max(13, Math.round(14 * win.uiScale))
                        font.bold: true
                        color: headerZoomInBtn.enabled ? studioHeader.colors.text : studioHeader.colors.disabled
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // Live auto-save status pill (matches the green "Sauvegardé" pill UX).
        Rectangle {
            id: headerSaveBadge
            objectName: "headerSaveBadge"
            visible: !!(win && win.store) && studioHeader.width >= 900
            Layout.preferredHeight: studioHeader.controlHeight
            implicitHeight: studioHeader.controlHeight
            implicitWidth: headerSaveRow.implicitWidth + Math.round(20 * win.uiScale)
            radius: studioHeader.controlRadius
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
                spacing: Math.round(6 * win.uiScale)
                Image {
                    visible: headerSaveBadge.isSaved
                    Layout.preferredWidth: Math.max(13, Math.round(14 * win.uiScale))
                    Layout.preferredHeight: Math.max(13, Math.round(14 * win.uiScale))
                    source: Qt.resolvedUrl("icons/actions/check.svg")
                    sourceSize: Qt.size(28, 28)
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
                    Layout.preferredWidth: Math.max(7, Math.round(8 * win.uiScale))
                    Layout.preferredHeight: Math.max(7, Math.round(8 * win.uiScale))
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
                    font.pixelSize: studioHeader.controlFontSize
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }

        Button {
            id: hideTrayBtn
            objectName: "hideToTrayButton"
            Layout.preferredWidth: studioHeader.controlHeight
            Layout.preferredHeight: studioHeader.controlHeight
            width: studioHeader.controlHeight
            height: studioHeader.controlHeight
            implicitWidth: studioHeader.controlHeight
            implicitHeight: studioHeader.controlHeight
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: studioHeader.tr("studio.header.hideToTray", null, "Masquer dans le tray")
            onClicked: win.hideRequested()
            background: Rectangle {
                radius: studioHeader.controlRadius
                color: hideTrayBtn.down ? studioHeader.colors.pressed
                    : hideTrayBtn.hovered ? studioHeader.colors.hover : studioHeader.colors.surface
                border.width: hideTrayBtn.hovered ? 1.5 : 1
                border.color: hideTrayBtn.hovered ? studioHeader.colors.accent : studioHeader.colors.border
                Behavior on color { ColorAnimation { duration: 110 } }
                Behavior on border.color { ColorAnimation { duration: 110 } }
            }
            contentItem: Item {
                Image {
                    anchors.centerIn: parent
                    width: Math.max(15, Math.round(16 * win.uiScale))
                    height: Math.max(15, Math.round(16 * win.uiScale))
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
