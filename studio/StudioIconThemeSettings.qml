import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette
import "PageIconLogic.js" as IconLogic

SplitView {
    id: root
    readonly property var editorColors: StudioPalette.forItem(root)
    required property var store
    property var iconThemes: null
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

    Layout.fillWidth: true
    Layout.fillHeight: true
    orientation: Qt.Horizontal
    handle: Rectangle {
        implicitWidth: 6
        color: SplitHandle.pressed || SplitHandle.hovered ? root.editorColors.accent : root.editorColors.bg
    }

    property string selectedThemeId: ""
    property bool importMonochrome: false
    readonly property string activeThemeId: (store && store.globalSettings && store.globalSettings.pageIconTheme)
        ? String(store.globalSettings.pageIconTheme)
        : "builtin"

    readonly property var themesList: {
        if (!iconThemes) return []
        iconThemes.revision
        return iconThemes.themes || []
    }

    readonly property var selectedTheme: {
        if (!iconThemes) return null
        iconThemes.revision
        const found = IconLogic.findTheme(themesList, selectedThemeId)
        if (found) return found
        return IconLogic.findTheme(themesList, activeThemeId) || (themesList.length > 0 ? themesList[0] : null)
    }

    function selectTheme(themeId) {
        selectedThemeId = themeId
        const entry = IconLogic.findTheme(themesList, themeId)
        if (entry && !entry.installed && !entry.previewCached && iconThemes && !iconThemes.busy) {
            iconThemes.previewTheme(themeId, false)
        }
    }

    onVisibleChanged: {
        if (visible && iconThemes) {
            if (!selectedThemeId) selectedThemeId = activeThemeId
            if (!iconThemes.loaded) iconThemes.refresh()
        }
    }

    Component.onCompleted: {
        selectedThemeId = activeThemeId
        if (iconThemes && !iconThemes.loaded) iconThemes.refresh()
    }

    // Left column: available & installed icon packs + local import controls.
    Rectangle {
        SplitView.preferredWidth: 340
        SplitView.minimumWidth: 270
        SplitView.maximumWidth: 460
        SplitView.fillHeight: true
        color: root.editorColors.panel
        radius: 8
        border.width: 1
        border.color: root.editorColors.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                StudioHeading {
                    Layout.fillWidth: true
                    theme: root.editorColors
                    text: root.tr("studio.pageIcons.availableThemes", null, "THÈMES DISPONIBLES")
                }
                StudioButton {
                    objectName: "iconThemesRefreshButton"
                    text: root.tr("studio.pageIcons.refresh", null, "Actualiser")
                    enabled: !!root.iconThemes && !root.iconThemes.busy
                    onClicked: root.iconThemes.refresh()
                }
            }

            // Status banner when downloading, installing or reporting an error.
            Rectangle {
                Layout.fillWidth: true
                visible: !!root.iconThemes && (root.iconThemes.busy || root.iconThemes.statusMessage.length > 0)
                implicitHeight: statusText.implicitHeight + 12
                radius: 6
                color: root.iconThemes && root.iconThemes.statusError ? root.editorColors.surface : root.editorColors.bg
                border.width: 1
                border.color: root.iconThemes && root.iconThemes.statusError ? root.editorColors.danger : root.editorColors.accent
                Text {
                    id: statusText
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                    text: root.iconThemes ? (root.iconThemes.statusMessage || (root.iconThemes.busy ? root.tr("studio.pageIcons.operationInProgress", null, "Opération en cours…") : "")) : ""
                    color: root.iconThemes && root.iconThemes.statusError ? root.editorColors.danger : root.editorColors.accentText
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
            }

            ScrollView {
                id: themeListScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: themeListBar
                    objectName: "iconThemesListScrollBar"
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: themeListScroll
                    x: themeListScroll.width - width
                    y: themeListScroll.topPadding
                    height: themeListScroll.availableHeight
                    z: 5
                    visible: canScroll
                    padding: 0
                    policy: ScrollBar.AsNeeded
                    width: 5
                    minimumSize: 0.14
                    Timer {
                        id: themeListHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: themeListBar.scrollingRecent = false
                    }
                    onPositionChanged: {
                        if (canScroll) {
                            scrollingRecent = true
                            themeListHideTimer.restart()
                        }
                    }
                    contentItem: Rectangle {
                        implicitWidth: 5
                        implicitHeight: 24
                        radius: 2
                        color: themeListBar.pressed ? root.editorColors.accent : root.editorColors.muted
                        opacity: !themeListBar.shown ? 0.0 : themeListBar.pressed ? 0.68 : themeListBar.hovered ? 0.50 : 0.30
                        Behavior on opacity { NumberAnimation { duration: themeListBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                    }
                    background: Item {}
                }

                ColumnLayout {
                    width: Math.max(0, themeListScroll.availableWidth - (themeListBar.canScroll ? 10 : 0))
                    spacing: 8

                    Repeater {
                        model: root.themesList
                        delegate: Rectangle {
                            id: themeCard
                            required property var modelData
                            readonly property bool isSelected: root.selectedTheme && root.selectedTheme.id === modelData.id
                            readonly property bool isActive: root.activeThemeId === modelData.id && !!modelData.installed
                            objectName: "iconThemeCard_" + modelData.id
                            Layout.fillWidth: true
                            implicitHeight: cardBody.implicitHeight + 18
                            radius: 7
                            color: isSelected ? root.editorColors.selected : cardMouse.containsMouse ? root.editorColors.hover : root.editorColors.surface
                            border.width: isSelected || isActive ? 2 : 1
                            border.color: isSelected ? root.editorColors.accent : isActive ? root.editorColors.accentText : root.editorColors.border

                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectTheme(themeCard.modelData.id)
                            }

                            ColumnLayout {
                                id: cardBody
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: themeCard.modelData.name
                                        color: root.editorColors.text
                                        font.pixelSize: 14
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        implicitWidth: badgeTxt.implicitWidth + 12
                                        implicitHeight: 20
                                        radius: 10
                                        color: themeCard.isActive ? root.editorColors.accent : root.editorColors.bg
                                        border.width: themeCard.isActive ? 0 : 1
                                        border.color: themeCard.modelData.installed ? root.editorColors.accent : root.editorColors.border
                                        Text {
                                            id: badgeTxt
                                            anchors.centerIn: parent
                                            text: themeCard.isActive ? root.tr("studio.pageIcons.badgeActive", null, "Actif") : themeCard.modelData.installed ? root.tr("studio.pageIcons.badgeInstalled", null, "Installé") : root.tr("studio.pageIcons.badgeAvailable", null, "Disponible")
                                            color: themeCard.isActive ? root.editorColors.onAccent : themeCard.modelData.installed ? root.editorColors.accentText : root.editorColors.muted
                                            font.pixelSize: 11
                                            font.bold: themeCard.isActive
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: (themeCard.modelData.sourceName || root.tr("studio.pageIcons.sourceLocal", null, "Local")) + " · " + root.trn("studio.pageIcons.iconCount", themeCard.modelData.iconCount || 0, null, "{count} icône", "{count} icônes")
                                        color: root.editorColors.muted
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        text: themeCard.modelData.monochrome ? root.tr("studio.pageIcons.monochrome", null, "Monochrome") : root.tr("studio.pageIcons.color", null, "Couleur")
                                        color: root.editorColors.muted
                                        font.pixelSize: 11
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.editorColors.border
                opacity: 0.65
            }

            // Local SVG folder / ZIP import box.
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                StudioHeading {
                    Layout.fillWidth: true
                    theme: root.editorColors
                    text: root.tr("studio.pageIcons.importLocalHeading", null, "IMPORTER UN PACK LOCAL")
                }
                Text {
                    Layout.fillWidth: true
                    text: root.tr("studio.pageIcons.importLocalNote", null, "Importe un dossier de fichiers SVG ou une archive .zip (avec ou sans manifest.json).")
                    color: root.editorColors.muted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
                StudioSwitch {
                    Layout.fillWidth: true
                    text: root.tr("studio.pageIcons.importMonochromeSwitch", null, "Teinter en monochrome (pack SVG uni)")
                    checked: root.importMonochrome
                    onToggled: root.importMonochrome = checked
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    StudioButton {
                        objectName: "iconThemesImportDirButton"
                        Layout.fillWidth: true
                        text: root.tr("studio.pageIcons.importDir", null, "Dossier SVG…")
                        enabled: !!root.iconThemes && !root.iconThemes.busy && root.store.ready
                        onClicked: root.iconThemes.pickAndImport("dir", root.importMonochrome)
                    }
                    StudioButton {
                        objectName: "iconThemesImportZipButton"
                        Layout.fillWidth: true
                        text: root.tr("studio.pageIcons.importZip", null, "Archive .zip…")
                        enabled: !!root.iconThemes && !root.iconThemes.busy && root.store.ready
                        onClicked: root.iconThemes.pickAndImport("zip", root.importMonochrome)
                    }
                }
            }
        }
    }

    // Right column: selected theme metadata, install/activate controls & visual icon grid preview.
    Rectangle {
        SplitView.fillWidth: true
        SplitView.minimumWidth: 360
        SplitView.fillHeight: true
        color: root.editorColors.panel
        radius: 8
        border.width: 1
        border.color: root.editorColors.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12
            visible: !!root.selectedTheme

            // Header + actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedTheme ? root.selectedTheme.name : ""
                        color: root.editorColors.text
                        font.pixelSize: 18
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedTheme
                            ? ((root.selectedTheme.author || "") + (root.selectedTheme.license ? " · " + root.selectedTheme.license : "") + (root.selectedTheme.sourceName ? " · " + root.selectedTheme.sourceName : ""))
                            : ""
                        color: root.editorColors.muted
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }
                }

                // Action buttons
                RowLayout {
                    spacing: 6
                    StudioButton {
                        objectName: "iconThemePreviewButton"
                        visible: !!root.selectedTheme && !root.selectedTheme.installed && !root.selectedTheme.builtin
                        text: root.selectedTheme && root.selectedTheme.previewCached ? root.tr("studio.pageIcons.reloadPreview", null, "Recharger l’aperçu") : root.tr("studio.pageIcons.preview", null, "Prévisualiser")
                        enabled: !!root.iconThemes && !root.iconThemes.busy
                        onClicked: root.iconThemes.previewTheme(root.selectedTheme.id, !!root.selectedTheme.previewCached)
                    }
                    StudioButton {
                        objectName: "iconThemeInstallButton"
                        visible: !!root.selectedTheme && !root.selectedTheme.installed && !root.selectedTheme.builtin
                        highlighted: true
                        text: root.iconThemes && root.iconThemes.busy && root.iconThemes.busyAction === "install" && root.iconThemes.busyThemeId === root.selectedTheme.id
                            ? root.tr("studio.pageIcons.downloading", null, "Téléchargement…")
                            : root.tr("studio.pageIcons.downloadAndActivate", null, "Télécharger et activer")
                        enabled: !!root.iconThemes && !root.iconThemes.busy && root.store.ready
                        onClicked: root.iconThemes.installTheme(root.selectedTheme.id, false, true)
                    }
                    StudioButton {
                        objectName: "iconThemeActivateButton"
                        visible: !!root.selectedTheme && !!root.selectedTheme.installed && root.activeThemeId !== root.selectedTheme.id
                        highlighted: true
                        text: root.tr("studio.pageIcons.activateTheme", null, "Activer ce thème")
                        enabled: !!root.iconThemes && !root.iconThemes.busy && root.store.ready
                        onClicked: root.iconThemes.activateTheme(root.selectedTheme.id)
                    }
                    StudioButton {
                        objectName: "iconThemeUpdateButton"
                        visible: !!root.selectedTheme && !!root.selectedTheme.installed && !root.selectedTheme.builtin && !root.selectedTheme.localImport
                        text: root.tr("studio.pageIcons.update", null, "Mettre à jour")
                        enabled: !!root.iconThemes && !root.iconThemes.busy && root.store.ready
                        onClicked: root.iconThemes.installTheme(root.selectedTheme.id, true, false)
                    }
                    StudioButton {
                        objectName: "iconThemeUninstallButton"
                        visible: !!root.selectedTheme && !!root.selectedTheme.installed && !root.selectedTheme.builtin
                        text: root.tr("studio.pageIcons.uninstall", null, "Désinstaller")
                        enabled: !!root.iconThemes && !root.iconThemes.busy && root.store.ready
                        onClicked: root.iconThemes.uninstallTheme(root.selectedTheme.id)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: !!root.selectedTheme && !!root.selectedTheme.description
                text: root.selectedTheme ? root.selectedTheme.description : ""
                color: root.editorColors.muted
                font.pixelSize: 13
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            // Live miniature preview: how icons look on an expanded page row and collapsed rail.
            Rectangle {
                id: sampleStrip
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 7
                color: root.editorColors.bg
                border.width: 1
                border.color: root.editorColors.border
                readonly property var sampleIcon: {
                    if (!root.selectedTheme || !root.selectedTheme.icons || root.selectedTheme.icons.length === 0) return null
                    const list = root.selectedTheme.icons
                    for (let i = 0; i < list.length; ++i) {
                        if (list[i].key === "music" || list[i].key === "home") {
                            if (IconLogic.iconPreviewSource(list[i])) return list[i]
                        }
                    }
                    for (let i = 0; i < list.length; ++i) {
                        if (IconLogic.iconPreviewSource(list[i])) return list[i]
                    }
                    return null
                }
                readonly property string sampleSource: sampleIcon ? IconLogic.iconPreviewSource(sampleIcon) : ""

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 12
                    Text {
                        text: root.tr("studio.pageIcons.columnPreviewHeading", null, "APERÇU COLONNE")
                        color: root.editorColors.muted
                        font.pixelSize: 11
                        font.bold: true
                    }
                    // Mock expanded page row (icon on the right of the title)
                    Rectangle {
                        Layout.preferredWidth: 196
                        Layout.preferredHeight: 34
                        radius: 6
                        color: root.editorColors.selected
                        border.width: 1
                        border.color: root.editorColors.accent
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: root.tr("studio.pageIcons.samplePageName", null, "Musique")
                                color: root.editorColors.text
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Image {
                                visible: sampleStrip.sampleSource !== ""
                                width: 16
                                height: 16
                                source: sampleStrip.sampleSource
                                sourceSize: Qt.size(32, 32)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                layer.enabled: visible && !!root.selectedTheme && !!root.selectedTheme.monochrome
                                layer.effect: MultiEffect {
                                    colorization: 1
                                    colorizationColor: root.editorColors.accentText
                                    autoPaddingEnabled: false
                                }
                            }
                        }
                    }
                    // Mock collapsed rail icon button
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 6
                        color: root.editorColors.selected
                        border.width: 1
                        border.color: root.editorColors.border
                        Rectangle {
                            width: 3
                            height: 20
                            radius: 2
                            anchors { left: parent.left; leftMargin: 2; verticalCenter: parent.verticalCenter }
                            color: root.editorColors.accent
                        }
                        Image {
                            anchors.centerIn: parent
                            visible: sampleStrip.sampleSource !== ""
                            width: 17
                            height: 17
                            source: sampleStrip.sampleSource
                            sourceSize: Qt.size(34, 34)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: visible && !!root.selectedTheme && !!root.selectedTheme.monochrome
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: root.editorColors.accentText
                                autoPaddingEnabled: false
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedTheme && root.selectedTheme.monochrome
                            ? root.tr("studio.pageIcons.monochromeRenderNote", null, "Rendu monochrome adapté au thème actif.")
                            : root.tr("studio.pageIcons.colorRenderNote", null, "Couleurs d’origine conservées.")
                        color: root.editorColors.muted
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
            }

            // Full icon grid preview
            ScrollView {
                id: previewGridScroll
                objectName: "iconThemePreviewScroll"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: previewGridBar
                    objectName: "iconThemePreviewScrollBar"
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: previewGridScroll
                    x: previewGridScroll.width - width
                    y: previewGridScroll.topPadding
                    height: previewGridScroll.availableHeight
                    z: 5
                    visible: canScroll
                    padding: 0
                    policy: ScrollBar.AsNeeded
                    width: 5
                    minimumSize: 0.14
                    Timer {
                        id: previewGridHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: previewGridBar.scrollingRecent = false
                    }
                    onPositionChanged: {
                        if (canScroll) {
                            scrollingRecent = true
                            previewGridHideTimer.restart()
                        }
                    }
                    contentItem: Rectangle {
                        implicitWidth: 5
                        implicitHeight: 24
                        radius: 2
                        color: previewGridBar.pressed ? root.editorColors.accent : root.editorColors.muted
                        opacity: !previewGridBar.shown ? 0.0 : previewGridBar.pressed ? 0.68 : previewGridBar.hovered ? 0.50 : 0.30
                        Behavior on opacity { NumberAnimation { duration: previewGridBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                    }
                    background: Item {}
                }

                Flow {
                    id: previewFlow
                    width: Math.max(0, previewGridScroll.availableWidth - (previewGridBar.canScroll ? 10 : 0))
                    spacing: 8

                    Repeater {
                        model: root.selectedTheme ? (root.selectedTheme.icons || []) : []
                        delegate: Rectangle {
                            id: iconTile
                            required property var modelData
                            readonly property string imgSource: IconLogic.iconPreviewSource(modelData)
                            width: 102
                            height: 78
                            radius: 7
                            color: root.editorColors.surface
                            border.width: 1
                            border.color: root.editorColors.border

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 5

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Image {
                                        anchors.centerIn: parent
                                        visible: iconTile.imgSource !== ""
                                        width: 28
                                        height: 28
                                        source: iconTile.imgSource
                                        sourceSize: Qt.size(56, 56)
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        layer.enabled: visible && !!root.selectedTheme && !!root.selectedTheme.monochrome
                                        layer.effect: MultiEffect {
                                            colorization: 1
                                            colorizationColor: root.editorColors.text
                                            autoPaddingEnabled: false
                                        }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: iconTile.imgSource === ""
                                        text: root.iconThemes && root.iconThemes.busy ? "…" : "?"
                                        color: root.editorColors.muted
                                        font.pixelSize: 15
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: iconTile.modelData.label || iconTile.modelData.key
                                    color: root.editorColors.text
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.tr("studio.pageIcons.footerNote", null, "Changer le thème actif met instantanément à jour les icônes de toutes les pages (repli automatique sur EdgeDeck Minimal si une icône manque).")
                color: root.editorColors.muted
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }
    }
}
